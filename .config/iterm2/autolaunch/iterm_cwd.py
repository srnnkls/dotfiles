#!/usr/bin/env python3
from __future__ import annotations

import asyncio
from dataclasses import dataclass
import json
import os
import shlex
import shutil
import socket
import subprocess
from typing import Protocol
from urllib.parse import quote

import iterm2


class SessionResolver(Protocol):
    async def __call__(self, session: iterm2.Session) -> str | None: ...


@dataclass(frozen=True)
class HerdrInvocation:
    session: str | None

    def pane_current_command(self, executable: str) -> list[str]:
        command = [executable]
        if self.session is not None:
            command.extend(("--session", self.session))
        return [*command, "pane", "current"]


def parse_herdr_invocation(command: str) -> HerdrInvocation | None:
    try:
        argv = shlex.split(command)
    except ValueError:
        return None
    if not argv or os.path.basename(argv[0]) != "herdr":
        return None

    args = argv[1:]
    if not args:
        return HerdrInvocation(session=None)
    if len(args) == 3 and args[:2] == ["session", "attach"]:
        session = args[2]
    elif len(args) == 2 and args[0] == "--session":
        session = args[1]
    elif len(args) == 1 and args[0].startswith("--session="):
        session = args[0].partition("=")[2]
    else:
        return None
    if not session or session.startswith("-"):
        return None
    return HerdrInvocation(session=session)


def foreground_herdr_invocation(pid: int | None) -> HerdrInvocation | None:
    if not pid:
        return None
    try:
        foreground_group = int(
            subprocess.run(
                ["/bin/ps", "-o", "tpgid=", "-p", str(pid)],
                capture_output=True,
                text=True,
                timeout=2,
                check=True,
            ).stdout
        )
        if foreground_group <= 0:
            return None
        command = subprocess.run(
            ["/bin/ps", "-ww", "-o", "command=", "-p", str(foreground_group)],
            capture_output=True,
            text=True,
            timeout=2,
            check=True,
        ).stdout.strip()
    except (OSError, subprocess.SubprocessError, ValueError):
        return None
    return parse_herdr_invocation(command)


SEARCH_PATH: tuple[str, ...] = (
    "~/.local/bin",
    "~/.local/share/mise/shims",
    "/opt/homebrew/bin",
    "/usr/local/bin",
)


def find_executable(name: str) -> str | None:
    search = os.environ.get("PATH", os.defpath).split(os.pathsep)
    search.extend(os.path.expanduser(entry) for entry in SEARCH_PATH)
    return shutil.which(name, path=os.pathsep.join(search))


def herdr_focused_cwd(invocation: HerdrInvocation) -> str | None:
    herdr = find_executable("herdr")
    if herdr is None:
        return None
    environment = os.environ.copy()
    for name in ("HERDR_PANE_ID", "HERDR_TAB_ID", "HERDR_WORKSPACE_ID"):
        environment.pop(name, None)
    try:
        out = subprocess.run(
            invocation.pane_current_command(herdr),
            capture_output=True,
            text=True,
            timeout=2,
            check=True,
            env=environment,
        ).stdout
        pane = json.loads(out)["result"]["pane"]
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
        return None
    for field in ("cwd", "foreground_cwd"):
        cwd = pane.get(field)
        if isinstance(cwd, str) and cwd:
            return cwd
    return None


async def resolve_herdr(session: iterm2.Session) -> str | None:
    pid = await session.async_get_variable("pid")
    invocation = foreground_herdr_invocation(pid)
    if invocation is None:
        return None
    return herdr_focused_cwd(invocation)


SESSION_RESOLVERS: tuple[SessionResolver, ...] = (resolve_herdr,)


def session_context(
    app: iterm2.App, session_id: str | None = None
) -> tuple[iterm2.Window, iterm2.Session] | None:
    if session_id is not None:
        session = app.get_session_by_id(session_id)
        if not session:
            return None
        window, _tab = app.get_window_and_tab_for_session(session)
        if not window:
            return None
        return window, session

    window = app.current_terminal_window
    if not window or not window.current_tab:
        return None
    session = window.current_tab.current_session
    if not session:
        return None
    return window, session


async def resolve_session_cwd(session: iterm2.Session) -> str | None:
    for resolver in SESSION_RESOLVERS:
        if cwd := await resolver(session):
            return cwd
    return await session.async_get_variable("path")


def osc7_current_directory(cwd: str) -> bytes | None:
    hostname = socket.gethostname()
    if (
        not os.path.isabs(cwd)
        or not hostname
        or not all(character.isalnum() or character in ".-" for character in hostname)
    ):
        return None
    uri = f"file://{hostname}{quote(cwd, safe='/')}"
    return f"\x1b]7;{uri}\x07".encode()


async def sync_herdr_cwd(session: iterm2.Session, synced_cwds: dict[str, str]) -> None:
    cwd = await resolve_herdr(session)
    if cwd is None:
        synced_cwds.pop(session.session_id, None)
        return
    if synced_cwds.get(session.session_id) == cwd:
        return
    sequence = osc7_current_directory(cwd)
    if sequence is None:
        return
    await session.async_inject(sequence)
    synced_cwds[session.session_id] = cwd


async def sync_all_herdr_cwds(app: iterm2.App, synced_cwds: dict[str, str]) -> None:
    for window in app.terminal_windows:
        for tab in window.tabs:
            for session in tab.sessions:
                await sync_herdr_cwd(session, synced_cwds)


async def resolve_cwd(app: iterm2.App, session_id: str | None = None) -> str | None:
    context = session_context(app, session_id)
    if not context:
        return None
    _window, session = context
    return await resolve_session_cwd(session)


async def open_tab_same_pwd(app: iterm2.App, session_id: str | None = None) -> None:
    context = session_context(app, session_id)
    if not context:
        return
    window, session = context
    cwd = await resolve_session_cwd(session)
    if not cwd:
        await window.async_create_tab()
        return
    profile = iterm2.LocalWriteOnlyProfile()
    profile.set_initial_directory_mode(
        iterm2.InitialWorkingDirectory.INITIAL_WORKING_DIRECTORY_CUSTOM
    )
    profile.set_custom_directory(cwd)
    await window.async_create_tab(profile_customizations=profile)


def open_in_emacs(cwd: str) -> None:
    opener = find_executable("e")
    if opener is None:
        return
    environment = os.environ.copy()
    environment["PATH"] = os.pathsep.join(
        (*(os.path.expanduser(entry) for entry in SEARCH_PATH), os.defpath)
    )
    subprocess.Popen([opener, "--gui", cwd], env=environment)


def new_tab_binding() -> iterm2.KeyBinding:
    return iterm2.KeyBinding(
        ord("t"),
        [iterm2.Modifier.COMMAND],
        iterm2.Keycode.ANSI_T,
        iterm2.BindingAction.INVOKE_SCRIPT_FUNCTION,
        "new_tab_same_pwd()",
        None,
        None,
    )


async def install_new_tab_binding(connection: iterm2.Connection) -> None:
    desired = new_tab_binding()
    bindings = await iterm2.async_get_global_key_bindings(connection)
    if desired in bindings:
        return
    bindings = [binding for binding in bindings if binding.key != desired.key]
    await iterm2.async_set_global_key_bindings(connection, [*bindings, desired])


async def main(connection: iterm2.Connection) -> None:
    app = await iterm2.async_get_app(connection)
    synced_cwds: dict[str, str] = {}
    pending_screen_syncs: set[str] = set()
    screen_sync_tasks: dict[str, asyncio.Task[None]] = {}

    async def sync_changed_session(
        _connection: iterm2.Connection,
        notification: iterm2.api_pb2.VariableChangedNotification,
    ) -> None:
        session = app.get_session_by_id(notification.identifier)
        if session is not None:
            await sync_herdr_cwd(session, synced_cwds)

    async def run_screen_syncs(session_id: str) -> None:
        try:
            while True:
                pending_screen_syncs.discard(session_id)
                session = app.get_session_by_id(session_id)
                if session is not None:
                    await sync_herdr_cwd(session, synced_cwds)
                await asyncio.sleep(0.5)
                if session_id not in pending_screen_syncs:
                    return
        except iterm2.rpc.RPCException:
            pass
        finally:
            screen_sync_tasks.pop(session_id, None)

    async def sync_updated_screen(
        _connection: iterm2.Connection,
        notification: iterm2.api_pb2.ScreenUpdateNotification,
    ) -> None:
        session_id = notification.session
        if session_id not in synced_cwds:
            return
        pending_screen_syncs.add(session_id)
        if session_id not in screen_sync_tasks:
            screen_sync_tasks[session_id] = asyncio.create_task(
                run_screen_syncs(session_id)
            )

    await iterm2.notifications.async_subscribe_to_variable_change_notification(
        connection,
        sync_changed_session,
        iterm2.VariableScopes.SESSION.value,
        "session.name",
        "all",
    )
    await iterm2.notifications.async_subscribe_to_screen_update_notification(
        connection,
        sync_updated_screen,
        None,
    )
    await sync_all_herdr_cwds(app, synced_cwds)

    @iterm2.RPC
    async def emacs_open_pwd(session_id=iterm2.Reference("id")) -> None:
        pwd = await resolve_cwd(app, session_id)
        if not pwd:
            return
        open_in_emacs(pwd)

    @iterm2.RPC
    async def new_tab_same_pwd(session_id=iterm2.Reference("id")) -> None:
        await open_tab_same_pwd(app, session_id)

    await emacs_open_pwd.async_register(connection)
    await new_tab_same_pwd.async_register(connection)
    await install_new_tab_binding(connection)
    await asyncio.Future()


if __name__ == "__main__":
    iterm2.run_forever(main)
