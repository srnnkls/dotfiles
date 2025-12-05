"""Tests for analysis pipeline functions.

Tests cover:
- Prompt analysis with keyword and pattern matching
- File analysis with path and content matching
- Priority sorting
- Integration with skill rules
"""

from __future__ import annotations

from pathlib import Path

import pytest

from skill_activation.analyzers import analyze_files, analyze_prompt
from skill_activation.types import (
    FileTrigger,
    PromptTrigger,
    SkillMatch,
    SkillRule,
    SkillRuleSet,
)


@pytest.fixture
def sample_rules() -> SkillRuleSet:
    """Sample skill rules for testing."""
    return {
        "python-domain-types": SkillRule(
            skill_name="python-domain-types",
            enforcement="suggest",
            priority="high",
            prompt_triggers=PromptTrigger(
                keywords=frozenset({"dataclass", "frozen", "type"}),
                intent_patterns=frozenset({"create.*dataclass"}),
            ),
            file_triggers=FileTrigger(
                path_patterns=frozenset({"src/**/types.py"}),
                content_patterns=frozenset({"@dataclass", "frozen=True"}),
            ),
        ),
        "python-composition": SkillRule(
            skill_name="python-composition",
            enforcement="suggest",
            priority="high",
            prompt_triggers=PromptTrigger(
                keywords=frozenset({"inheritance", "protocol"}),
                intent_patterns=frozenset({"avoid.*inheritance"}),
            ),
            file_triggers=FileTrigger(
                path_patterns=frozenset({"src/**/*.py"}),
                content_patterns=frozenset({"@staticmethod"}),
            ),
        ),
        "python-quality": SkillRule(
            skill_name="python-quality",
            enforcement="suggest",
            priority="low",
            prompt_triggers=PromptTrigger(
                keywords=frozenset({"refactor", "quality"}),
                intent_patterns=frozenset({"improve.*code"}),
            ),
            file_triggers=FileTrigger(
                path_patterns=frozenset({"src/**/*.py"}),
                content_patterns=frozenset({"# ===+"}),
            ),
        ),
    }


class TestAnalyzePrompt:
    """Tests for prompt analysis."""

    def test_keyword_match(self, sample_rules: SkillRuleSet) -> None:
        """Match skills by keywords."""
        prompt = "create a dataclass"
        matches = analyze_prompt(prompt, sample_rules)

        assert len(matches) == 1
        assert matches[0].skill_name == "python-domain-types"
        assert matches[0].priority == "high"

    def test_pattern_match(self, sample_rules: SkillRuleSet) -> None:
        """Match skills by intent patterns."""
        prompt = "avoid inheritance and use composition"
        matches = analyze_prompt(prompt, sample_rules)

        assert len(matches) == 1
        assert matches[0].skill_name == "python-composition"

    def test_multiple_matches(self, sample_rules: SkillRuleSet) -> None:
        """Match multiple skills."""
        prompt = "create a dataclass and avoid inheritance"
        matches = analyze_prompt(prompt, sample_rules)

        assert len(matches) == 2
        skill_names = {m.skill_name for m in matches}
        assert skill_names == {"python-domain-types", "python-composition"}

    def test_priority_sorting(self, sample_rules: SkillRuleSet) -> None:
        """Sort matches by priority (high first)."""
        prompt = "refactor this dataclass"
        matches = analyze_prompt(prompt, sample_rules)

        priorities = [m.priority for m in matches]
        assert priorities == ["high", "low"]

    def test_no_match(self, sample_rules: SkillRuleSet) -> None:
        """Return empty list when no matches."""
        prompt = "something unrelated"
        matches = analyze_prompt(prompt, sample_rules)

        assert matches == []

    def test_empty_input(self, sample_rules: SkillRuleSet) -> None:
        """Handle empty prompt or rules."""
        assert analyze_prompt("", sample_rules) == []
        assert analyze_prompt("test", {}) == []

    def test_match_reason(self, sample_rules: SkillRuleSet) -> None:
        """Include reason in match result."""
        prompt = "create a dataclass"
        matches = analyze_prompt(prompt, sample_rules)

        assert len(matches) == 1
        assert "dataclass" in matches[0].reason.lower()


class TestAnalyzeFiles:
    """Tests for file analysis."""

    def test_path_pattern_match(
        self, sample_rules: SkillRuleSet, tmp_path: Path
    ) -> None:
        """Match skills by file path patterns."""
        file = tmp_path / "src" / "feature_link" / "types.py"
        file.parent.mkdir(parents=True)
        file.write_text("# empty")

        matches = analyze_files([file], sample_rules)

        skill_names = {m.skill_name for m in matches}
        assert "python-domain-types" in skill_names

    def test_content_pattern_match(
        self, sample_rules: SkillRuleSet, tmp_path: Path
    ) -> None:
        """Match skills by file content patterns."""
        file = tmp_path / "test.py"
        file.write_text("@staticmethod\ndef foo(): pass")

        matches = analyze_files([file], sample_rules)

        assert len(matches) == 1
        assert matches[0].skill_name == "python-composition"

    def test_multiple_files(self, sample_rules: SkillRuleSet, tmp_path: Path) -> None:
        """Analyze multiple files."""
        file1 = tmp_path / "src" / "types.py"
        file1.parent.mkdir(parents=True)
        file1.write_text("@dataclass")

        file2 = tmp_path / "src" / "utils.py"
        file2.write_text("@staticmethod")

        matches = analyze_files([file1, file2], sample_rules)

        skill_names = {m.skill_name for m in matches}
        assert "python-domain-types" in skill_names
        assert "python-composition" in skill_names

    def test_priority_sorting(self, sample_rules: SkillRuleSet, tmp_path: Path) -> None:
        """Sort matches by priority."""
        file1 = tmp_path / "src" / "types.py"
        file1.parent.mkdir(parents=True)
        file1.write_text("@dataclass\n# ====")

        matches = analyze_files([file1], sample_rules)

        priorities = [m.priority for m in matches]
        assert priorities[0] == "high"
        if len(priorities) > 1:
            assert priorities[-1] == "low"

    def test_no_match(self, sample_rules: SkillRuleSet, tmp_path: Path) -> None:
        """Return empty list when no matches."""
        file = tmp_path / "README.md"
        file.write_text("# Documentation")

        matches = analyze_files([file], sample_rules)

        assert matches == []

    def test_empty_input(self, sample_rules: SkillRuleSet) -> None:
        """Handle empty file list or rules."""
        assert analyze_files([], sample_rules) == []
        assert analyze_files([Path("test.py")], {}) == []

    def test_match_reason_includes_files(
        self, sample_rules: SkillRuleSet, tmp_path: Path
    ) -> None:
        """Match reason includes matched file names."""
        file = tmp_path / "src" / "types.py"
        file.parent.mkdir(parents=True)
        file.write_text("@dataclass")

        matches = analyze_files([file], sample_rules)

        assert len(matches) >= 1
        assert "types.py" in matches[0].reason
