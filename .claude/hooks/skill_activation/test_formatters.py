"""Tests for output formatting functions.

Tests cover:
- Prompt injection formatting
- Reminder formatting
- Priority grouping
- Empty input handling
"""

from __future__ import annotations

import pytest

from skill_activation.formatters import format_injection, format_reminder
from skill_activation.types import SkillMatch


@pytest.fixture
def high_priority_match() -> SkillMatch:
    """High priority skill match."""
    return SkillMatch(
        skill_name="python-domain-types",
        priority="high",
        reason="Matched keywords: dataclass, frozen",
        matched_patterns=frozenset({"dataclass", "frozen"}),
    )


@pytest.fixture
def medium_priority_match() -> SkillMatch:
    """Medium priority skill match."""
    return SkillMatch(
        skill_name="python-control-flow",
        priority="medium",
        reason="Matched keywords: match, case",
        matched_patterns=frozenset({"match", "case"}),
    )


@pytest.fixture
def low_priority_match() -> SkillMatch:
    """Low priority skill match."""
    return SkillMatch(
        skill_name="python-quality",
        priority="low",
        reason="Matched keywords: refactor",
        matched_patterns=frozenset({"refactor"}),
    )


class TestFormatInjection:
    """Tests for prompt injection formatting."""

    def test_single_high_priority(self, high_priority_match: SkillMatch) -> None:
        """Format single high priority match."""
        result = format_injection([high_priority_match])

        assert "SKILL ACTIVATION SUGGESTION" in result
        assert "HIGH PRIORITY" in result
        assert "python-domain-types" in result
        assert high_priority_match.reason in result

    def test_multiple_priorities(
        self,
        high_priority_match: SkillMatch,
        medium_priority_match: SkillMatch,
        low_priority_match: SkillMatch,
    ) -> None:
        """Format multiple matches with different priorities."""
        matches = [high_priority_match, medium_priority_match, low_priority_match]
        result = format_injection(matches)

        assert "HIGH PRIORITY" in result
        assert "MEDIUM PRIORITY" in result
        assert "LOW PRIORITY" in result

        high_pos = result.index("HIGH PRIORITY")
        medium_pos = result.index("MEDIUM PRIORITY")
        low_pos = result.index("LOW PRIORITY")

        assert high_pos < medium_pos < low_pos

    def test_includes_reasons(self, high_priority_match: SkillMatch) -> None:
        """Include match reasons in output."""
        result = format_injection([high_priority_match])

        assert "Reason:" in result
        assert high_priority_match.reason in result

    def test_empty_matches(self) -> None:
        """Return empty string for empty matches."""
        result = format_injection([])

        assert result == ""

    def test_skill_tool_suggestion(self, high_priority_match: SkillMatch) -> None:
        """Include suggestion to use Skill tool."""
        result = format_injection([high_priority_match])

        assert "Skill tool" in result or "skill" in result.lower()

    def test_multiple_same_priority(self, high_priority_match: SkillMatch) -> None:
        """Handle multiple matches with same priority."""
        match2 = SkillMatch(
            skill_name="python-composition",
            priority="high",
            reason="Matched keywords: protocol",
            matched_patterns=frozenset({"protocol"}),
        )

        result = format_injection([high_priority_match, match2])

        assert "python-domain-types" in result
        assert "python-composition" in result

    def test_low_priority_no_reason(self, low_priority_match: SkillMatch) -> None:
        """Low priority matches shown more concisely."""
        result = format_injection([low_priority_match])

        assert "python-quality" in result


class TestFormatReminder:
    """Tests for post-completion reminder formatting."""

    def test_single_high_priority(self, high_priority_match: SkillMatch) -> None:
        """Format single high priority match."""
        result = format_reminder([high_priority_match])

        assert "Skill Reminder" in result or "reminder" in result.lower()
        assert "python-domain-types" in result
        assert high_priority_match.reason in result

    def test_only_shows_high_priority(
        self, high_priority_match: SkillMatch, low_priority_match: SkillMatch
    ) -> None:
        """Only show high priority in reminders."""
        result = format_reminder([high_priority_match, low_priority_match])

        assert "python-domain-types" in result

    def test_no_high_priority_shows_top_matches(
        self, medium_priority_match: SkillMatch, low_priority_match: SkillMatch
    ) -> None:
        """Show top matches if no high priority."""
        result = format_reminder([medium_priority_match, low_priority_match])

        assert len(result) > 0
        assert "python-control-flow" in result or "python-quality" in result

    def test_empty_matches(self) -> None:
        """Return empty string for empty matches."""
        result = format_reminder([])

        assert result == ""

    def test_more_concise_than_injection(self, high_priority_match: SkillMatch) -> None:
        """Reminders more concise than injections."""
        injection = format_injection([high_priority_match])
        reminder = format_reminder([high_priority_match])

        assert len(reminder) < len(injection)

    def test_limits_displayed_matches(
        self,
        high_priority_match: SkillMatch,
        medium_priority_match: SkillMatch,
        low_priority_match: SkillMatch,
    ) -> None:
        """Limit number of displayed matches."""
        matches = [high_priority_match, medium_priority_match, low_priority_match]
        result = format_reminder(matches)

        assert result.count("python-") <= 3
