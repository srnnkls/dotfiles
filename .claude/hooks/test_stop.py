"""Tests for stop.py hook detection functions.

Tests cover:
- extract_file_paths from tool results
- detect_exit_plan_mode
- detect_completed_todos
- detect_spec_create_completed
- detect_all_todos_completed
"""

from __future__ import annotations

from pathlib import Path

from stop import (
    detect_all_todos_completed,
    detect_completed_todos,
    detect_exit_plan_mode,
    detect_spec_create_completed,
    extract_file_paths,
)


# --- extract_file_paths tests ---


def test_extract_file_paths_from_tool_results() -> None:
    """Extract file_path from tool results."""
    data = {
        "tool_results": [
            {"tool_name": "Edit", "file_path": "/src/main.py"},
            {"tool_name": "Write", "file_path": "/src/utils.py"},
        ]
    }

    paths = extract_file_paths(data)

    assert len(paths) == 2
    assert Path("/src/main.py") in paths
    assert Path("/src/utils.py") in paths


def test_extract_file_paths_from_files_array() -> None:
    """Extract from files array."""
    data = {"files": ["/src/main.py", "/src/utils.py"]}

    paths = extract_file_paths(data)

    assert len(paths) == 2


def test_extract_file_paths_combined_sources() -> None:
    """Extract from both tool_results and files."""
    data = {
        "tool_results": [{"file_path": "/src/a.py"}],
        "files": ["/src/b.py"],
    }

    paths = extract_file_paths(data)

    assert len(paths) == 2


def test_extract_file_paths_empty_data() -> None:
    """Handle empty data."""
    paths = extract_file_paths({})

    assert paths == []


def test_extract_file_paths_invalid_entries_skipped() -> None:
    """Skip invalid entries gracefully."""
    data = {
        "tool_results": [
            {"file_path": "/valid.py"},
            "not a dict",
            {"no_file_path": True},
        ]
    }

    paths = extract_file_paths(data)

    assert len(paths) == 1


# --- detect_exit_plan_mode tests ---


def test_detect_exit_plan_mode_present() -> None:
    """Detect ExitPlanMode tool usage."""
    data = {
        "tool_results": [
            {"tool_name": "Read", "file_path": "/file.py"},
            {"tool_name": "ExitPlanMode"},
        ]
    }

    assert detect_exit_plan_mode(data) is True


def test_detect_exit_plan_mode_absent() -> None:
    """Return False when no ExitPlanMode."""
    data = {
        "tool_results": [
            {"tool_name": "Read"},
            {"tool_name": "Write"},
        ]
    }

    assert detect_exit_plan_mode(data) is False


def test_detect_exit_plan_mode_empty_results() -> None:
    """Handle empty tool_results."""
    assert detect_exit_plan_mode({}) is False
    assert detect_exit_plan_mode({"tool_results": []}) is False


# --- detect_completed_todos tests ---


def test_detect_completed_todos_present() -> None:
    """Detect when todo is marked completed."""
    data = {
        "tool_results": [
            {
                "tool_name": "TodoWrite",
                "parameters": {
                    "todos": [
                        {"content": "Task 1", "status": "completed"},
                        {"content": "Task 2", "status": "pending"},
                    ]
                },
            }
        ]
    }

    assert detect_completed_todos(data) is True


def test_detect_completed_todos_none_completed() -> None:
    """Return False when no todos completed."""
    data = {
        "tool_results": [
            {
                "tool_name": "TodoWrite",
                "parameters": {
                    "todos": [
                        {"content": "Task 1", "status": "in_progress"},
                        {"content": "Task 2", "status": "pending"},
                    ]
                },
            }
        ]
    }

    assert detect_completed_todos(data) is False


def test_detect_completed_todos_non_todo_tools() -> None:
    """Ignore non-TodoWrite tools."""
    data = {
        "tool_results": [
            {"tool_name": "Edit", "parameters": {"status": "completed"}},
        ]
    }

    assert detect_completed_todos(data) is False


def test_detect_completed_todos_empty_results() -> None:
    """Handle empty tool_results."""
    assert detect_completed_todos({}) is False


# --- detect_spec_create_completed tests ---


def test_detect_spec_create_completed_present() -> None:
    """Detect spec-create skill invocation."""
    data = {
        "tool_results": [
            {
                "tool_name": "Skill",
                "parameters": {"skill": "spec-create"},
            }
        ]
    }

    assert detect_spec_create_completed(data) is True


def test_detect_spec_create_completed_different_skill() -> None:
    """Return False for different skill."""
    data = {
        "tool_results": [
            {
                "tool_name": "Skill",
                "parameters": {"skill": "code-review"},
            }
        ]
    }

    assert detect_spec_create_completed(data) is False


def test_detect_spec_create_completed_non_skill_tool() -> None:
    """Ignore non-Skill tools."""
    data = {
        "tool_results": [
            {"tool_name": "Edit", "parameters": {"skill": "spec-create"}},
        ]
    }

    assert detect_spec_create_completed(data) is False


# --- detect_all_todos_completed tests ---


def test_detect_all_todos_completed_all_done() -> None:
    """Detect when all todos are completed."""
    data = {
        "tool_results": [
            {
                "tool_name": "TodoWrite",
                "parameters": {
                    "todos": [
                        {"content": "Task 1", "status": "completed"},
                        {"content": "Task 2", "status": "completed"},
                    ]
                },
            }
        ]
    }

    assert detect_all_todos_completed(data) is True


def test_detect_all_todos_completed_some_incomplete() -> None:
    """Return False when some todos not completed."""
    data = {
        "tool_results": [
            {
                "tool_name": "TodoWrite",
                "parameters": {
                    "todos": [
                        {"content": "Task 1", "status": "completed"},
                        {"content": "Task 2", "status": "in_progress"},
                    ]
                },
            }
        ]
    }

    assert detect_all_todos_completed(data) is False


def test_detect_all_todos_completed_empty_todos() -> None:
    """Return False for empty todos list."""
    data = {
        "tool_results": [
            {
                "tool_name": "TodoWrite",
                "parameters": {"todos": []},
            }
        ]
    }

    assert detect_all_todos_completed(data) is False
