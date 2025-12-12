#!/usr/bin/env -S uv run
# /// script
# requires-python = ">=3.13"
# dependencies = [
#   "pydantic>=2.0.0",
# ]
# ///

"""Stop hook entrypoint.

Thin wrapper that delegates to dispatch system.
All workflow transitions (ExitPlanMode, todo completion, etc.) are now
handled by declarative rules in rules.json.
"""

from __future__ import annotations

import json
import sys

from dispatch import configure_logging, dispatch

configure_logging()


def main() -> None:
    """Run Stop hook."""
    try:
        raw_input = sys.stdin.read()
        data = json.loads(raw_input)
        dispatch("Stop", data)
    except Exception:
        pass

    sys.exit(0)


if __name__ == "__main__":
    main()
