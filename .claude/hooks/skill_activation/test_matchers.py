"""Tests for pattern matching functions.

Tests cover:
- Keyword matching with word boundaries
- Case-insensitive matching
- Regex pattern matching
- File path glob matching
- File content pattern matching
- Edge cases and error handling
"""

from __future__ import annotations

from pathlib import Path

import pytest

from skill_activation.matchers import (
    match_file_content,
    match_file_paths,
    match_keywords,
    match_regex_patterns,
)


# --- match_keywords tests ---


def test_match_keywords_simple() -> None:
    """Match single keyword in text."""
    keywords = frozenset({"dataclass"})
    text = "create a dataclass"
    result = match_keywords(text, keywords)
    assert result == frozenset({"dataclass"})


def test_match_keywords_case_insensitive() -> None:
    """Keywords match case-insensitively."""
    keywords = frozenset({"dataclass"})
    text = "Create a DATACLASS"
    result = match_keywords(text, keywords)
    assert result == frozenset({"dataclass"})


def test_match_keywords_word_boundary() -> None:
    """Keywords respect word boundaries."""
    keywords = frozenset({"class"})
    text = "dataclass is not class"
    result = match_keywords(text, keywords)
    assert result == frozenset({"class"})


def test_match_keywords_multiple() -> None:
    """Match multiple keywords."""
    keywords = frozenset({"dataclass", "frozen", "type"})
    text = "create a frozen dataclass type"
    result = match_keywords(text, keywords)
    assert result == frozenset({"dataclass", "frozen", "type"})


def test_match_keywords_no_match() -> None:
    """Return empty set when no matches."""
    keywords = frozenset({"dataclass"})
    text = "create a function"
    result = match_keywords(text, keywords)
    assert result == frozenset()


def test_match_keywords_empty_input() -> None:
    """Handle empty text or keywords."""
    assert match_keywords("", frozenset({"dataclass"})) == frozenset()
    assert match_keywords("text", frozenset()) == frozenset()
    assert match_keywords("", frozenset()) == frozenset()


# --- match_regex_patterns tests ---


def test_match_regex_simple() -> None:
    """Match simple regex pattern."""
    patterns = frozenset({"create.*dataclass"})
    text = "create a dataclass"
    result = match_regex_patterns(text, patterns)
    assert result == frozenset({"create.*dataclass"})


def test_match_regex_case_insensitive() -> None:
    """Patterns match case-insensitively."""
    patterns = frozenset({"create.*dataclass"})
    text = "CREATE A DATACLASS"
    result = match_regex_patterns(text, patterns)
    assert result == frozenset({"create.*dataclass"})


def test_match_regex_multiple() -> None:
    """Match multiple patterns."""
    patterns = frozenset({"create.*dataclass", "frozen.*True"})
    text = "create a frozen dataclass with frozen=True"
    result = match_regex_patterns(text, patterns)
    assert result == patterns


def test_match_regex_no_match() -> None:
    """Return empty set when no matches."""
    patterns = frozenset({"create.*dataclass"})
    text = "delete a function"
    result = match_regex_patterns(text, patterns)
    assert result == frozenset()


def test_match_regex_invalid_pattern() -> None:
    """Skip invalid regex patterns."""
    patterns = frozenset({"[invalid"})
    text = "some text"
    result = match_regex_patterns(text, patterns)
    assert result == frozenset()


def test_match_regex_empty_input() -> None:
    """Handle empty text or patterns."""
    assert match_regex_patterns("", frozenset({".*"})) == frozenset()
    assert match_regex_patterns("text", frozenset()) == frozenset()


# --- match_file_paths tests ---


def test_match_file_paths_simple_glob() -> None:
    """Match simple glob pattern."""
    path = Path("src/types.py")
    patterns = frozenset({"src/*.py"})
    assert match_file_paths(path, patterns) is True


def test_match_file_paths_recursive_glob() -> None:
    """Match recursive glob pattern."""
    path = Path("src/feature_link/types.py")
    patterns = frozenset({"src/**/*.py"})
    assert match_file_paths(path, patterns) is True


def test_match_file_paths_no_match() -> None:
    """Return False when no match."""
    path = Path("tests/test_types.py")
    patterns = frozenset({"src/**/*.py"})
    assert match_file_paths(path, patterns) is False


def test_match_file_paths_multiple_patterns() -> None:
    """Match any of multiple patterns."""
    path = Path("src/types.py")
    patterns = frozenset({"src/*.py", "tests/*.py"})
    assert match_file_paths(path, patterns) is True


def test_match_file_paths_empty_patterns() -> None:
    """Return False for empty patterns."""
    path = Path("src/types.py")
    assert match_file_paths(path, frozenset()) is False


# --- match_file_content tests ---


def test_match_file_content_simple(tmp_path: Path) -> None:
    """Match pattern in file content."""
    file = tmp_path / "test.py"
    file.write_text("@dataclass\nclass Foo:\n    pass")

    patterns = frozenset({"@dataclass"})
    result = match_file_content(file, patterns)
    assert result == frozenset({"@dataclass"})


def test_match_file_content_regex(tmp_path: Path) -> None:
    """Match regex pattern in file."""
    file = tmp_path / "test.py"
    file.write_text("class Foo(BaseClass):\n    pass")

    patterns = frozenset({r"class\s+\w+\("})
    result = match_file_content(file, patterns)
    assert result == frozenset({r"class\s+\w+\("})


def test_match_file_content_no_match(tmp_path: Path) -> None:
    """Return empty set when no match."""
    file = tmp_path / "test.py"
    file.write_text("def foo():\n    pass")

    patterns = frozenset({"@dataclass"})
    result = match_file_content(file, patterns)
    assert result == frozenset()


def test_match_file_content_nonexistent() -> None:
    """Handle nonexistent file gracefully."""
    file = Path("/nonexistent/file.py")
    patterns = frozenset({"@dataclass"})
    result = match_file_content(file, patterns)
    assert result == frozenset()


def test_match_file_content_max_bytes(tmp_path: Path) -> None:
    """Only read up to max_bytes."""
    file = tmp_path / "test.py"
    content = "x" * 20000 + "@dataclass"
    file.write_text(content)

    patterns = frozenset({"@dataclass"})
    result = match_file_content(file, patterns, max_bytes=10000)
    assert result == frozenset()


def test_match_file_content_empty_patterns(tmp_path: Path) -> None:
    """Return empty set for empty patterns."""
    file = tmp_path / "test.py"
    file.write_text("@dataclass\nclass Foo:\n    pass")

    result = match_file_content(file, frozenset())
    assert result == frozenset()
