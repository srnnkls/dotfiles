#!/usr/bin/env -S uv run
# /// script
# requires-python = ">=3.13"
# ///

"""SubagentStop hook: Verify TDD evidence and suggest follow-up skills.

Reads subagent output from stdin (JSON), checks for required tdd_evidence section,
blocks completion if missing or incomplete. On success, suggests relevant skills
via skill_activation system.

Non-blocking for non-implementer subagents.

Exit codes:
- 0: Allow (evidence found or not an implementer)
- Non-zero output to stdout triggers block with message

Debug mode: Set TDD_HOOK_LOG_LEVEL=DEBUG to enable debug logging.
"""

from __future__ import annotations

import json
import logging
import os
import re
import sys

LOG_LEVEL = os.environ.get("TDD_HOOK_LOG_LEVEL", "WARNING")
logging.basicConfig(
    level=getattr(logging, LOG_LEVEL),
    format="%(levelname)s: %(message)s",
    stream=sys.stderr,
)
logger = logging.getLogger(__name__)


IMPLEMENTER_PATTERNS = [
    r"implement",
    r"task-implementer",
    r"Implement Task",
]

REQUIRED_EVIDENCE_FIELDS = [
    "tests_written",
    "red_output",
    "green_output",
    "all_tests_pass",
]


def is_implementer_subagent(data: dict) -> bool:
    """Check if this subagent is an implementer."""
    description = data.get("description", "")
    transcript_path = data.get("transcript_path", "")
    agent_type = data.get("agent_type", "")

    combined = f"{description} {transcript_path} {agent_type}".lower()

    for pattern in IMPLEMENTER_PATTERNS:
        if re.search(pattern, combined, re.IGNORECASE):
            logger.debug("Matched implementer pattern: %s", pattern)
            return True

    logger.debug("Not an implementer subagent")
    return False


def extract_tdd_evidence(data: dict) -> dict | None:
    """Extract TDD evidence from subagent output."""
    output_text = data.get("last_response", "") or data.get("output", "")

    if not output_text:
        transcript = data.get("transcript", [])
        if transcript and isinstance(transcript, list):
            for entry in reversed(transcript):
                if isinstance(entry, dict) and "content" in entry:
                    output_text = entry.get("content", "")
                    break

    if not output_text:
        logger.debug("No output text found in subagent data")
        return None

    pattern = r"tdd_evidence:\s*\n((?:\s+.+\n?)+)"
    match = re.search(pattern, output_text, re.MULTILINE)

    if not match:
        logger.debug("No tdd_evidence block found in output")
        return None

    evidence_text = match.group(0)
    logger.debug("Found tdd_evidence block")

    missing_fields = []
    for field in REQUIRED_EVIDENCE_FIELDS:
        if field not in evidence_text:
            missing_fields.append(field)

    if missing_fields:
        logger.debug("Missing fields in tdd_evidence: %s", missing_fields)
        return {"valid": False, "raw": evidence_text, "missing": missing_fields}

    has_red = "FAILED" in evidence_text or "failed" in evidence_text.lower()
    has_green = "PASSED" in evidence_text or "passed" in evidence_text.lower()

    if not has_red:
        logger.debug("No RED (failure) evidence found")
        return {
            "valid": False,
            "raw": evidence_text,
            "missing": ["red_output must show FAILED"],
        }

    if not has_green:
        logger.debug("No GREEN (pass) evidence found")
        return {
            "valid": False,
            "raw": evidence_text,
            "missing": ["green_output must show PASSED"],
        }

    logger.debug("TDD evidence is valid")
    return {"valid": True, "raw": evidence_text}


def inject_skill_suggestions(data: dict) -> None:
    """Inject skill suggestions via skill_activation system."""
    try:
        from skill_activation import analyze_hook, load_skill_rules
        from skill_activation.formatters import format_injection

        rules = load_skill_rules()

        # Build context for SubagentStop hook
        context = {
            "description": data.get("description", ""),
            "description_patterns": data.get("description", ""),
            "agent_type": data.get("agent_type", ""),
            "agent_types": data.get("agent_type", ""),
            "subagent_type": data.get("subagent_type", data.get("agent_type", "")),
        }

        matches = analyze_hook("SubagentStop", context, rules)

        if matches:
            reminder = format_injection(matches)
            output = {
                "hookSpecificOutput": {
                    "hookEventName": "SubagentStop",
                    "additionalContext": reminder,
                }
            }
            print(json.dumps(output))
            logger.debug(
                "Injected skill suggestions: %s", [m.skill_name for m in matches]
            )

    except Exception as e:
        logger.debug("Failed to inject skill suggestions: %s", e)


def main() -> None:
    """Run SubagentStop hook."""
    try:
        raw_input = sys.stdin.read()
        logger.debug("Read %d bytes from stdin", len(raw_input))

        data = json.loads(raw_input)
        logger.debug("Parsed JSON with keys: %s", list(data.keys()))

        if not is_implementer_subagent(data):
            logger.debug("Not an implementer subagent, allowing stop")
            sys.exit(0)

        evidence = extract_tdd_evidence(data)

        if evidence is None:
            print(
                json.dumps(
                    {
                        "decision": "block",
                        "reason": (
                            "TDD evidence missing. You must provide tdd_evidence "
                            "section with: tests_written, red_output (test failure), "
                            "green_output (test pass), all_tests_pass."
                        ),
                    }
                )
            )
            sys.exit(0)

        if not evidence.get("valid"):
            missing = evidence.get("missing", [])
            print(
                json.dumps(
                    {
                        "decision": "block",
                        "reason": (
                            f"TDD evidence incomplete. Missing: {', '.join(missing)}. "
                            "Show RED (FAILED) then GREEN (PASSED) for each test."
                        ),
                    }
                )
            )
            sys.exit(0)

        logger.debug("TDD evidence valid, allowing stop")

        # Inject skill suggestions via skill_activation system
        inject_skill_suggestions(data)

        sys.exit(0)

    except json.JSONDecodeError as e:
        logger.error("Failed to parse JSON input: %s", e)
        sys.exit(0)
    except Exception as e:
        logger.error("Error in SubagentStop hook: %s", e, exc_info=True)
        sys.exit(0)


if __name__ == "__main__":
    main()
