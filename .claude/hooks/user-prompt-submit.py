#!/usr/bin/env python3
"""UserPromptSubmit hook: Inject skill activation reminders into Claude's context.

Reads prompt from stdin (JSON), analyzes for skill matches, outputs additionalContext
with skill suggestions if matches found.

Fail-safe: On any error, outputs empty JSON (no blocking, no context injection).

Debug mode: Set SKILL_ACTIVATION_LOG_LEVEL=DEBUG to enable debug logging.
"""

from __future__ import annotations

import json
import logging
import sys

from skill_activation import (
    analyze_prompt,
    configure_logging,
    load_skill_rules,
)
from skill_activation.formatters import format_injection

configure_logging()
logger = logging.getLogger(__name__)


def main() -> None:
    """Run UserPromptSubmit hook."""
    input_data = None

    try:
        # Read input from stdin once
        raw_input = sys.stdin.read()
        logger.debug("Read %d bytes from stdin", len(raw_input))

        input_data = json.loads(raw_input)
        logger.debug("Parsed JSON with keys: %s", list(input_data.keys()))

        # Extract prompt
        prompt = input_data.get("prompt", "")
        if not prompt:
            logger.debug("No prompt found, passing through unchanged")
            json.dump(input_data, sys.stdout)
            sys.stdout.flush()
            return

        logger.debug("Analyzing prompt (%d chars)", len(prompt))

        # Load skill rules and analyze prompt
        rules = load_skill_rules()
        logger.debug("Loaded %d skill rules", len(rules))

        matches = analyze_prompt(prompt, rules)
        logger.debug("Found %d skill matches", len(matches))

        # If matches found, inject reminder using additionalContext
        if matches:
            skill_names = [m.skill_name for m in matches]
            logger.debug("Injecting skills: %s", ", ".join(skill_names))
            reminder = format_injection(matches)
            output = {
                "hookSpecificOutput": {
                    "hookEventName": "UserPromptSubmit",
                    "additionalContext": reminder,
                }
            }
            json.dump(output, sys.stdout)
            logger.debug("Successfully injected context for %d skills", len(matches))
        else:
            # No matches - output empty JSON (no blocking, no additional context)
            json.dump({}, sys.stdout)
            logger.debug("No matches found, no context injected")

        sys.stdout.flush()

    except Exception as e:
        # Fail-safe: On error, output empty JSON (no blocking, no context injection)
        logger.error("Error processing prompt: %s", e, exc_info=True)
        json.dump({}, sys.stdout)
        sys.stdout.flush()
        logger.debug("Output empty JSON after error")


if __name__ == "__main__":
    main()
