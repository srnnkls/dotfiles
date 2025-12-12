#!/usr/bin/env -S uv run
# /// script
# requires-python = ">=3.13"
# dependencies = [
#   "pydantic>=2.0.0",
#   "pydantic-settings>=2.0.0",
# ]
# ///

"""StopEvent hook: Show gentle skill reminders after file edits and task completions.

Reads tool results from stdin (JSON), extracts edited file paths and completed todos,
analyzes for skill matches, prints gentle reminder to stdout.

Non-blocking: Always exits successfully (exit code 0).

Debug mode: Set SKILL_ACTIVATION_LOG_LEVEL=DEBUG to enable debug logging.
"""

from __future__ import annotations

import json
import logging
import sys
from pathlib import Path

from skill_activation import (
    analyze_files,
    configure_logging,
    load_skill_rules,
)
from skill_activation.formatters import format_reminder
from skill_activation.types import SkillMatch

configure_logging()
logger = logging.getLogger(__name__)


def extract_file_paths(data: dict) -> list[Path]:
    """Extract file paths from tool results.

    Looks for file_path fields in tool results from Edit/Write tools.

    Args:
        data: JSON data from stdin.

    Returns:
        List of Path objects for edited files.
    """
    paths: list[Path] = []

    logger.debug("Extracting file paths from data with keys: %s", list(data.keys()))

    tool_results = data.get("tool_results", [])
    logger.debug("Found %d tool results", len(tool_results))

    for result in tool_results:
        if isinstance(result, dict):
            if "file_path" in result:
                try:
                    path = Path(result["file_path"])
                    paths.append(path)
                    logger.debug("Extracted file path: %s", path)
                except Exception as e:
                    logger.warning("Failed to parse file_path: %s", e)
                    continue

    files = data.get("files", [])
    logger.debug("Found %d files in files array", len(files))

    for file_path in files:
        if isinstance(file_path, str):
            try:
                path = Path(file_path)
                paths.append(path)
                logger.debug("Extracted file path from files array: %s", path)
            except Exception as e:
                logger.warning("Failed to parse file path: %s", e)
                continue

    logger.debug("Extracted total of %d file paths", len(paths))
    return paths


def detect_exit_plan_mode(data: dict) -> bool:
    """Detect if ExitPlanMode tool was used.

    Args:
        data: JSON data from stdin containing tool results.

    Returns:
        True if ExitPlanMode was called, False otherwise.
    """
    logger.debug("Checking for ExitPlanMode in tool results")

    tool_results = data.get("tool_results", [])

    for result in tool_results:
        if not isinstance(result, dict):
            continue

        tool_name = result.get("tool_name", "")
        if tool_name == "ExitPlanMode":
            logger.debug("Found ExitPlanMode tool usage")
            return True

    logger.debug("No ExitPlanMode found")
    return False


def detect_completed_todos(data: dict) -> bool:
    """Detect if any todos were marked as completed.

    Args:
        data: JSON data from stdin containing tool results.

    Returns:
        True if any todo was marked as completed, False otherwise.
    """
    logger.debug("Checking for completed todos in tool results")

    tool_results = data.get("tool_results", [])

    for result in tool_results:
        if not isinstance(result, dict):
            continue

        # Check if this is a TodoWrite result
        tool_name = result.get("tool_name", "")
        if tool_name != "TodoWrite":
            continue

        # Look for todos in the parameters (what was written)
        params = result.get("parameters", {})
        if not isinstance(params, dict):
            continue

        todos = params.get("todos", [])
        if not isinstance(todos, list):
            continue

        # Check if any todo has status "completed"
        for todo in todos:
            if isinstance(todo, dict) and todo.get("status") == "completed":
                logger.debug("Found completed todo: %s", todo.get("content", ""))
                return True

    logger.debug("No completed todos found")
    return False


def detect_spec_create_completed(data: dict) -> bool:
    """Detect if spec-create skill was just invoked.

    Args:
        data: JSON data from stdin containing tool results.

    Returns:
        True if spec-create skill was called, False otherwise.
    """
    logger.debug("Checking for spec-create skill invocation")

    for result in data.get("tool_results", []):
        if not isinstance(result, dict):
            continue
        if result.get("tool_name") != "Skill":
            continue
        params = result.get("parameters", {})
        if params.get("skill") == "spec-create":
            logger.debug("Found spec-create skill invocation")
            return True

    logger.debug("No spec-create skill invocation found")
    return False


def detect_all_todos_completed(data: dict) -> bool:
    """Detect if all todos are now completed (spec finished).

    Args:
        data: JSON data from stdin containing tool results.

    Returns:
        True if all todos are completed, False otherwise.
    """
    logger.debug("Checking if all todos are completed")

    for result in data.get("tool_results", []):
        if not isinstance(result, dict):
            continue
        if result.get("tool_name") != "TodoWrite":
            continue

        todos = result.get("parameters", {}).get("todos", [])
        if not todos:
            continue

        # All todos must be completed
        if all(t.get("status") == "completed" for t in todos if isinstance(t, dict)):
            logger.debug("All todos are completed")
            return True

    logger.debug("Not all todos completed")
    return False


def main() -> None:
    """Run StopEvent hook."""
    try:
        raw_input = sys.stdin.read()
        logger.debug("Read %d bytes from stdin", len(raw_input))

        input_data = json.loads(raw_input)

        # Analyze file edits
        file_paths = extract_file_paths(input_data)
        matches: list[SkillMatch] = []

        if file_paths:
            logger.debug("Analyzing %d files", len(file_paths))
            rules = load_skill_rules()
            logger.debug("Loaded %d skill rules", len(rules))
            matches.extend(analyze_files(file_paths, rules))
            logger.debug("Found %d skill matches from file analysis", len(matches))

        if detect_completed_todos(input_data):
            logger.debug("Completed todo detected, adding spec-update reminder")
            spec_update_match = SkillMatch(
                skill_name="spec-update",
                priority="low",
                reason="Task completed - sync to tasks.md with /spec.update or edit directly",
                matched_patterns=frozenset({"todo:completed"}),
            )
            matches.append(spec_update_match)

        if detect_exit_plan_mode(input_data):
            logger.debug("ExitPlanMode detected, adding spec-create reminder")
            spec_create_match = SkillMatch(
                skill_name="spec-create",
                priority="high",
                reason="Plan approved - use /spec.create to generate tracking documents",
                matched_patterns=frozenset({"tool:ExitPlanMode"}),
            )
            matches.append(spec_create_match)

        if detect_spec_create_completed(input_data):
            logger.debug("spec-create completed, adding spec.execute reminder")
            spec_execute_match = SkillMatch(
                skill_name="spec.execute",
                priority="high",
                reason="Spec created - run /spec.execute to begin task execution",
                matched_patterns=frozenset({"skill:spec-create"}),
            )
            matches.append(spec_execute_match)

        if detect_all_todos_completed(input_data):
            logger.debug("All todos completed, adding spec.archive reminder")
            spec_archive_match = SkillMatch(
                skill_name="spec.archive",
                priority="high",
                reason="All tasks completed - run /spec.archive to archive the spec",
                matched_patterns=frozenset({"todos:all-completed"}),
            )
            matches.append(spec_archive_match)

        if matches:
            skill_names = [m.skill_name for m in matches]
            logger.debug("Showing reminders for: %s", ", ".join(skill_names))
            reminder = format_reminder(matches)
            print(reminder, file=sys.stdout)
            sys.stdout.flush()

    except Exception as e:
        logger.error("Error in stop hook: %s", e, exc_info=True)

    sys.exit(0)


if __name__ == "__main__":
    main()
