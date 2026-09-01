from __future__ import annotations

import json
import os
import shutil
import subprocess

import iterm2


def focused_cwd() -> str | None:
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


def is_foreground(pid: int | None) -> bool:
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


async def active_cwd(app: iterm2.App) -> str | None:
    window = app.current_terminal_window
    if not window or not window.current_tab:
        return None
    session = window.current_tab.current_session
    if not session:
        return None
    job = await session.async_get_variable("jobName")
    is_herdr = bool(job and os.path.basename(job) == "herdr")
    if not is_herdr:
        pid = await session.async_get_variable("pid")
        is_herdr = is_foreground(pid)
    if is_herdr:
        if cwd := focused_cwd():
            return cwd
    return await session.async_get_variable("path")
