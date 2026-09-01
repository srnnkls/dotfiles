#!/usr/bin/env python3
from __future__ import annotations

import asyncio
from importlib import import_module
from pathlib import Path
import subprocess
import sys

import iterm2

_CONTEXT_DIRECTORY = Path.home() / ".config" / "iterm2"
sys.path.insert(0, str(_CONTEXT_DIRECTORY))
try:
    herdr_context = import_module("herdr_context")
finally:
    sys.path.pop(0)


async def open_tab_same_pwd(app: iterm2.App) -> None:
    window = app.current_terminal_window
    if not window:
        return
    cwd = await herdr_context.active_cwd(app)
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
        pwd = await herdr_context.active_cwd(app)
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
