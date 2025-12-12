#!/usr/bin/env -S uv run
# /// script
# requires-python = ">=3.13"
# dependencies = [
#   "pydantic>=2.0.0",
# ]
# ///

"""UserPromptSubmit hook entrypoint.

Thin wrapper that delegates to dispatch system.
"""

from __future__ import annotations

import json
import sys

from dispatch import configure_logging, dispatch

configure_logging()


def main() -> None:
    """Run UserPromptSubmit hook."""
    try:
        raw_input = sys.stdin.read()
        data = json.loads(raw_input)
        dispatch("UserPromptSubmit", data)
    except Exception:
        json.dump({}, sys.stdout)
        sys.stdout.flush()


if __name__ == "__main__":
    main()
