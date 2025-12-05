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


class TestMatchKeywords:
    """Tests for keyword matching with word boundaries."""

    def test_simple_keyword_match(self) -> None:
        """Match single keyword in text."""
        keywords = frozenset({"dataclass"})
        text = "create a dataclass"
        result = match_keywords(text, keywords)
        assert result == frozenset({"dataclass"})

    def test_case_insensitive(self) -> None:
        """Keywords match case-insensitively."""
        keywords = frozenset({"dataclass"})
        text = "Create a DATACLASS"
        result = match_keywords(text, keywords)
        assert result == frozenset({"dataclass"})

    def test_word_boundary(self) -> None:
        """Keywords respect word boundaries."""
        keywords = frozenset({"class"})
        text = "dataclass is not class"
        result = match_keywords(text, keywords)
        assert result == frozenset({"class"})

    def test_multiple_keywords(self) -> None:
        """Match multiple keywords."""
        keywords = frozenset({"dataclass", "frozen", "type"})
        text = "create a frozen dataclass type"
        result = match_keywords(text, keywords)
        assert result == frozenset({"dataclass", "frozen", "type"})

    def test_no_match(self) -> None:
        """Return empty set when no matches."""
        keywords = frozenset({"dataclass"})
        text = "create a function"
        result = match_keywords(text, keywords)
        assert result == frozenset()

    def test_empty_input(self) -> None:
        """Handle empty text or keywords."""
        assert match_keywords("", frozenset({"dataclass"})) == frozenset()
        assert match_keywords("text", frozenset()) == frozenset()
        assert match_keywords("", frozenset()) == frozenset()


class TestMatchRegexPatterns:
    """Tests for regex pattern matching."""

    def test_simple_pattern(self) -> None:
        """Match simple regex pattern."""
        patterns = frozenset({"create.*dataclass"})
        text = "create a dataclass"
        result = match_regex_patterns(text, patterns)
        assert result == frozenset({"create.*dataclass"})

    def test_case_insensitive(self) -> None:
        """Patterns match case-insensitively."""
        patterns = frozenset({"create.*dataclass"})
        text = "CREATE A DATACLASS"
        result = match_regex_patterns(text, patterns)
        assert result == frozenset({"create.*dataclass"})

    def test_multiple_patterns(self) -> None:
        """Match multiple patterns."""
        patterns = frozenset({"create.*dataclass", "frozen.*True"})
        text = "create a frozen dataclass with frozen=True"
        result = match_regex_patterns(text, patterns)
        assert result == patterns

    def test_no_match(self) -> None:
        """Return empty set when no matches."""
        patterns = frozenset({"create.*dataclass"})
        text = "delete a function"
        result = match_regex_patterns(text, patterns)
        assert result == frozenset()

    def test_invalid_regex(self) -> None:
        """Skip invalid regex patterns."""
        patterns = frozenset({"[invalid"})
        text = "some text"
        result = match_regex_patterns(text, patterns)
        assert result == frozenset()

    def test_empty_input(self) -> None:
        """Handle empty text or patterns."""
        assert match_regex_patterns("", frozenset({".*"})) == frozenset()
        assert match_regex_patterns("text", frozenset()) == frozenset()


class TestMatchFilePaths:
    """Tests for file path glob matching."""

    def test_simple_glob(self) -> None:
        """Match simple glob pattern."""
        path = Path("src/types.py")
        patterns = frozenset({"src/*.py"})
        assert match_file_paths(path, patterns) is True

    def test_recursive_glob(self) -> None:
        """Match recursive glob pattern."""
        path = Path("src/feature_link/types.py")
        patterns = frozenset({"src/**/*.py"})
        assert match_file_paths(path, patterns) is True

    def test_no_match(self) -> None:
        """Return False when no match."""
        path = Path("tests/test_types.py")
        patterns = frozenset({"src/**/*.py"})
        assert match_file_paths(path, patterns) is False

    def test_multiple_patterns(self) -> None:
        """Match any of multiple patterns."""
        path = Path("src/types.py")
        patterns = frozenset({"src/*.py", "tests/*.py"})
        assert match_file_paths(path, patterns) is True

    def test_empty_patterns(self) -> None:
        """Return False for empty patterns."""
        path = Path("src/types.py")
        assert match_file_paths(path, frozenset()) is False


class TestMatchFileContent:
    """Tests for file content pattern matching."""

    def test_match_in_file(self, tmp_path: Path) -> None:
        """Match pattern in file content."""
        file = tmp_path / "test.py"
        file.write_text("@dataclass\nclass Foo:\n    pass")

        patterns = frozenset({"@dataclass"})
        result = match_file_content(file, patterns)
        assert result == frozenset({"@dataclass"})

    def test_regex_pattern(self, tmp_path: Path) -> None:
        """Match regex pattern in file."""
        file = tmp_path / "test.py"
        file.write_text("class Foo(BaseClass):\n    pass")

        patterns = frozenset({r"class\s+\w+\("})
        result = match_file_content(file, patterns)
        assert result == frozenset({r"class\s+\w+\("})

    def test_no_match(self, tmp_path: Path) -> None:
        """Return empty set when no match."""
        file = tmp_path / "test.py"
        file.write_text("def foo():\n    pass")

        patterns = frozenset({"@dataclass"})
        result = match_file_content(file, patterns)
        assert result == frozenset()

    def test_nonexistent_file(self) -> None:
        """Handle nonexistent file gracefully."""
        file = Path("/nonexistent/file.py")
        patterns = frozenset({"@dataclass"})
        result = match_file_content(file, patterns)
        assert result == frozenset()

    def test_max_bytes(self, tmp_path: Path) -> None:
        """Only read up to max_bytes."""
        file = tmp_path / "test.py"
        content = "x" * 20000 + "@dataclass"
        file.write_text(content)

        patterns = frozenset({"@dataclass"})
        result = match_file_content(file, patterns, max_bytes=10000)
        assert result == frozenset()

    def test_empty_patterns(self, tmp_path: Path) -> None:
        """Return empty set for empty patterns."""
        file = tmp_path / "test.py"
        file.write_text("@dataclass\nclass Foo:\n    pass")

        result = match_file_content(file, frozenset())
        assert result == frozenset()
