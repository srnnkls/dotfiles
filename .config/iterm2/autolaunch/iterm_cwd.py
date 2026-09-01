#!/usr/bin/env python3
from __future__ import annotations

import asyncio
import json
import os
import shutil
import subprocess
from typing import Protocol

import iterm2


class SessionResolver(Protocol):
    async def __call__(self, session: iterm2.Session) -> str | None: ...


def herdr_focused_cwd() -> str | None:
    herdr = shutil.which("herdr") or os.path.expanduser(
        "~/.local/share/mise/installs/herdr/latest/herdr"
    )
    environment = os.environ.copy()
    for name in ("HERDR_PANE_ID", "HERDR_TAB_ID", "HERDR_WORKSPACE_ID"):
        environment.pop(name, None)
    try:
        out = subprocess.run(
            [herdr, "pane", "current"],
            capture_output=True,
            text=True,
            timeout=2,
            check=True,
            env=environment,
        ).stdout
        pane = json.loads(out)["result"]["pane"]
    except (OSError, subprocess.SubprocessError, ValueError, KeyError):
        return None
    return pane.get("foreground_cwd") or pane.get("cwd")


def herdr_is_foreground(pid: int | None) -> bool:
    if not pid:
        return False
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
            return False
        command = subprocess.run(
            ["/bin/ps", "-o", "comm=", "-p", str(foreground_group)],
            capture_output=True,
            text=True,
            timeout=2,
            check=True,
        ).stdout.strip()
    except (OSError, subprocess.SubprocessError, ValueError):
        return False
    return os.path.basename(command) == "herdr"


async def resolve_herdr(session: iterm2.Session) -> str | None:
    job = await session.async_get_variable("jobName")
    active = bool(job and os.path.basename(job) == "herdr")
    if not active:
        pid = await session.async_get_variable("pid")
        active = herdr_is_foreground(pid)
    if active:
        return herdr_focused_cwd()
    return None


SESSION_RESOLVERS: tuple[SessionResolver, ...] = (resolve_herdr,)


async def resolve_cwd(app: iterm2.App) -> str | None:
    window = app.current_terminal_window
    if not window or not window.current_tab:
        return None
    session = window.current_tab.current_session
    if not session:
        return None
    for resolver in SESSION_RESOLVERS:
        if cwd := await resolver(session):
            return cwd
    return await session.async_get_variable("path")


async def open_tab_same_pwd(app: iterm2.App) -> None:
    window = app.current_terminal_window
    if not window:
        return
    cwd = await resolve_cwd(app)
    if not cwd:
        await window.async_create_tab()
        return
    profile = iterm2.LocalWriteOnlyProfile()
    profile.set_initial_directory_mode(
        iterm2.InitialWorkingDirectory.INITIAL_WORKING_DIRECTORY_CUSTOM
    )
    profile.set_custom_directory(cwd)
    await window.async_create_tab(profile_customizations=profile)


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

    @iterm2.RPC
    async def emacs_open_pwd() -> None:
        pwd = await resolve_cwd(app)
        if not pwd:
            return
        subprocess.Popen(["/usr/local/bin/emacsclient", "-n", pwd])
        subprocess.Popen(["open", "-a", "/Applications/Emacs.app"])

    @iterm2.RPC
    async def new_tab_same_pwd() -> None:
        await open_tab_same_pwd(app)

    await emacs_open_pwd.async_register(connection)
    await new_tab_same_pwd.async_register(connection)
    await install_new_tab_binding(connection)
    await asyncio.Future()


if __name__ == "__main__":
    iterm2.run_forever(main)
