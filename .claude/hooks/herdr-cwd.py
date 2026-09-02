#!/usr/bin/env python3
from __future__ import annotations

import json
import os
import socket
import sys
from urllib.parse import quote

CWD_SOCKET_ENV = "CLD_CWD_SOCKET"


def osc7_current_directory(cwd: object) -> bytes | None:
    if not isinstance(cwd, str) or not os.path.isabs(cwd):
        return None
    uri = f"file://{quote(cwd, safe='/')}"
    return f"\x1b]7;{uri}\x1b\\".encode()


def sync_cld_cwd(cwd: str) -> None:
    socket_path = os.environ.get(CWD_SOCKET_ENV)
    if not socket_path:
        return
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as client:
            client.connect(socket_path)
            client.sendall(os.fsencode(cwd))
    except OSError:
        pass


def main() -> int:
    if (
        os.environ.get("HERDR_ENV") != "1"
        or not os.environ.get("HERDR_SOCKET_PATH")
        or not os.environ.get("HERDR_PANE_ID")
    ):
        return 0
    try:
        payload = json.load(sys.stdin)
    except (OSError, json.JSONDecodeError):
        return 0
    if not isinstance(payload, dict) or payload.get("agent_id"):
        return 0
    cwd = payload.get("cwd")
    sequence = osc7_current_directory(cwd)
    if sequence is None or not isinstance(cwd, str):
        return 0
    sync_cld_cwd(cwd)
    try:
        with open("/dev/tty", "wb", buffering=0) as terminal:
            terminal.write(sequence)
    except OSError:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
