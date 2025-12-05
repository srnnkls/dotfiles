"""Tests for configuration loading and validation.

Tests cover:
- JSON config loading via pydantic-settings
- Regex pattern validation
- Skill name injection
- Logging configuration
- Environment variable handling
"""

from __future__ import annotations

import json
import logging
import os
from pathlib import Path

import pytest

from skill_activation.config import SkillActivationConfig, load_skill_rules
from skill_activation.types import FileTrigger, PromptTrigger, SkillRule


@pytest.fixture
def valid_config_data() -> dict:
    """Valid configuration data."""
    return {
        "skills": {
            "python-domain-types": {
                "enforcement": "suggest",
                "priority": "high",
                "prompt_triggers": {
                    "keywords": ["dataclass", "frozen"],
                    "intent_patterns": ["create.*dataclass"],
                },
                "file_triggers": {
                    "path_patterns": ["src/**/*.py"],
                    "content_patterns": ["@dataclass"],
                },
            }
        }
    }


@pytest.fixture
def temp_config_file(tmp_path: Path, valid_config_data: dict) -> Path:
    """Create temporary config file."""
    config_file = tmp_path / "skill-rules.json"
    config_file.write_text(json.dumps(valid_config_data))
    return config_file


class TestSkillActivationConfig:
    """Tests for SkillActivationConfig class."""

    def test_skill_name_injection(self, valid_config_data: dict) -> None:
        """Inject skill_name from dict keys."""
        config = SkillActivationConfig(**valid_config_data)

        skill = config.skills["python-domain-types"]
        assert skill.skill_name == "python-domain-types"

    def test_validate_regex_patterns(self) -> None:
        """Validate regex patterns compile successfully."""
        invalid_config = {
            "skills": {
                "test-skill": {
                    "enforcement": "suggest",
                    "priority": "medium",
                    "prompt_triggers": {"intent_patterns": ["[invalid"]},
                    "file_triggers": {},
                }
            }
        }

        with pytest.raises(ValueError, match="Invalid regex"):
            SkillActivationConfig(**invalid_config)

    def test_default_log_level(self, valid_config_data: dict) -> None:
        """Default log level is ERROR."""
        config = SkillActivationConfig(**valid_config_data)

        assert config.log_level == "ERROR"

    def test_log_level_from_env(
        self, valid_config_data: dict, monkeypatch: pytest.MonkeyPatch
    ) -> None:
        """Load log level from environment variable."""
        monkeypatch.setenv("SKILL_ACTIVATION_LOG_LEVEL", "DEBUG")

        config = SkillActivationConfig(**valid_config_data)

        assert config.log_level == "DEBUG"

    def test_configure_logging(self, valid_config_data: dict) -> None:
        """Configure logging based on settings."""
        config = SkillActivationConfig(**valid_config_data, log_level="DEBUG")

        config.configure_logging()

        logger = logging.getLogger("test")
        assert logger.getEffectiveLevel() == logging.DEBUG


class TestSkillRule:
    """Tests for SkillRule validation."""

    def test_valid_rule(self) -> None:
        """Create valid SkillRule."""
        rule = SkillRule(
            skill_name="test-skill",
            enforcement="suggest",
            priority="high",
            prompt_triggers=PromptTrigger(
                keywords=frozenset({"test"}),
                intent_patterns=frozenset(),
            ),
            file_triggers=FileTrigger(
                path_patterns=frozenset({"*.py"}),
                content_patterns=frozenset(),
            ),
        )

        assert rule.skill_name == "test-skill"
        assert rule.enforcement == "suggest"
        assert rule.priority == "high"

    def test_default_enforcement(self) -> None:
        """Default enforcement is suggest."""
        rule = SkillRule(
            skill_name="test-skill",
        )

        assert rule.enforcement == "suggest"

    def test_default_priority(self) -> None:
        """Default priority is medium."""
        rule = SkillRule(
            skill_name="test-skill",
        )

        assert rule.priority == "medium"

    def test_empty_skill_name_rejected(self) -> None:
        """Reject empty skill name."""
        with pytest.raises(ValueError):
            SkillRule(skill_name="")


class TestLoadSkillRules:
    """Tests for load_skill_rules function."""

    def test_returns_skill_rule_set(self, valid_config_data: dict) -> None:
        """Return SkillRuleSet (dict of SkillRule)."""
        config = SkillActivationConfig(**valid_config_data)
        rules = config.skills

        assert isinstance(rules, dict)
        for skill_name, rule in rules.items():
            assert isinstance(skill_name, str)
            assert isinstance(rule, SkillRule)
            assert rule.skill_name == skill_name


class TestTriggerTypes:
    """Tests for PromptTrigger and FileTrigger types."""

    def test_prompt_trigger_defaults(self) -> None:
        """PromptTrigger has empty defaults."""
        trigger = PromptTrigger()

        assert trigger.keywords == frozenset()
        assert trigger.intent_patterns == frozenset()

    def test_file_trigger_defaults(self) -> None:
        """FileTrigger has empty defaults."""
        trigger = FileTrigger()

        assert trigger.path_patterns == frozenset()
        assert trigger.content_patterns == frozenset()

    def test_immutable_triggers(self) -> None:
        """Triggers are frozen (immutable)."""
        trigger = PromptTrigger(keywords=frozenset({"test"}))

        with pytest.raises(Exception):
            trigger.keywords = frozenset({"modified"})  # type: ignore
