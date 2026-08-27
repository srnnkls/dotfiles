#!/usr/bin/env -S uv run

from __future__ import annotations

import asyncio
import importlib.util
import json
import os
import subprocess
import sys
from pathlib import Path
from types import ModuleType, SimpleNamespace
from unittest.mock import AsyncMock, Mock, patch


class Binding:
    def __init__(
        self,
        character: int,
        modifiers: list[object],
        keycode: object,
        action: object,
        param: str,
        version: int | None,
        label: str | None,
    ) -> None:
        self.key = (character, *modifiers, keycode)
        self.action = action
        self.param = param


def load_script() -> tuple[ModuleType, SimpleNamespace]:
    iterm2 = SimpleNamespace(
        InitialWorkingDirectory=SimpleNamespace(
            INITIAL_WORKING_DIRECTORY_CUSTOM="custom"
        ),
        LocalWriteOnlyProfile=Mock,
        Modifier=SimpleNamespace(COMMAND="command"),
        Keycode=SimpleNamespace(ANSI_T="t-key"),
        BindingAction=SimpleNamespace(INVOKE_SCRIPT_FUNCTION="invoke"),
        KeyBinding=Binding,
    )
    sys.modules["iterm2"] = iterm2
    path = Path(__file__).resolve().parents[1] / ".config/iterm2/emacs_open_pwd.py"
    spec = importlib.util.spec_from_file_location("emacs_open_pwd", path)
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module, iterm2


def test_new_tab_uses_herdr_directory_fallback_ladder() -> None:
    module, iterm2 = load_script()
    session = SimpleNamespace(
        async_get_variable=AsyncMock(
            side_effect=lambda name: {
                "jobName": "/opt/homebrew/bin/herdr",
                "path": "/Users/srnnkls",
            }[name]
        )
    )
    window = SimpleNamespace(
        current_tab=SimpleNamespace(current_session=session),
        async_create_tab=AsyncMock(),
    )
    app = SimpleNamespace(current_terminal_window=window)
    profiles = [Mock(), Mock(), Mock()]
    iterm2.LocalWriteOnlyProfile = Mock(side_effect=profiles)
    inherited_context = {
        "HERDR_PANE_ID": "stale-pane",
        "HERDR_TAB_ID": "stale-tab",
        "HERDR_WORKSPACE_ID": "stale-workspace",
    }

    foreground = Mock(
        return_value=SimpleNamespace(
            stdout=json.dumps(
                {
                    "result": {
                        "pane": {
                            "foreground_cwd": "/Users/srnnkls/projects/oxfeed",
                            "cwd": "/Users/srnnkls/projects",
                        }
                    }
                }
            )
        )
    )
    with (
        patch.dict(os.environ, inherited_context),
        patch.object(module.subprocess, "run", foreground),
    ):
        asyncio.run(module.open_tab_same_pwd(app))
    child_environment = foreground.call_args.kwargs["env"]
    assert inherited_context.keys().isdisjoint(child_environment)

    pane = Mock(
        return_value=SimpleNamespace(
            stdout=json.dumps(
                {"result": {"pane": {"cwd": "/Users/srnnkls/projects/herdr.el"}}}
            )
        )
    )
    with patch.object(module.subprocess, "run", pane):
        asyncio.run(module.open_tab_same_pwd(app))

    unavailable = Mock(side_effect=subprocess.CalledProcessError(1, "herdr"))
    with patch.object(module.subprocess, "run", unavailable):
        asyncio.run(module.open_tab_same_pwd(app))

    expected_directories = [
        "/Users/srnnkls/projects/oxfeed",
        "/Users/srnnkls/projects/herdr.el",
        "/Users/srnnkls",
    ]
    for profile, directory in zip(profiles, expected_directories, strict=True):
        profile.set_initial_directory_mode.assert_called_once_with("custom")
        profile.set_custom_directory.assert_called_once_with(directory)
    assert window.async_create_tab.await_count == 3


def test_command_t_invokes_new_tab_function() -> None:
    module, iterm2 = load_script()
    command_e = SimpleNamespace(key="command-e")
    stale_command_t = SimpleNamespace(key=module.new_tab_binding().key)
    iterm2.async_get_global_key_bindings = AsyncMock(
        return_value=[command_e, stale_command_t]
    )
    iterm2.async_set_global_key_bindings = AsyncMock()

    asyncio.run(module.install_new_tab_binding(object()))

    bindings = iterm2.async_set_global_key_bindings.await_args.args[1]
    assert bindings[0] is command_e
    assert bindings[1].key == stale_command_t.key
    assert bindings[1].action == "invoke"
    assert bindings[1].param == "new_tab_same_pwd()"


def main() -> None:
    test_new_tab_uses_herdr_directory_fallback_ladder()
    test_command_t_invokes_new_tab_function()
    print("iTerm2 working-directory checks passed")


if __name__ == "__main__":
    main()
