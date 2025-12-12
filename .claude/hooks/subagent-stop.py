#!/usr/bin/env -S uv run
# /// script
# requires-python = ">=3.13"
# dependencies = [
#   "pydantic>=2.0.0",
# ]
# ///

"""SubagentStop hook entrypoint.

Thin wrapper that delegates to dispatch system.
TDD evidence verification is now handled by declarative rules via output_missing trigger.
"""

from __future__ import annotations

import json
import sys

from dispatch import configure_logging, dispatch

configure_logging()


def main() -> None:
    """Run SubagentStop hook."""
    try:
        raw_input = sys.stdin.read()
        data = json.loads(raw_input)
        dispatch("SubagentStop", data)
    except Exception:
        pass

    sys.exit(0)


if __name__ == "__main__":
    main()
