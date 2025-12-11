"""Tests for configuration loading and validation.

Tests cover:
- JSON config loading via pydantic-settings
- Regex pattern validation
- Skill name injection
- Trigger transformation
- Logging configuration
- Environment variable handling
"""

from __future__ import annotations

import json
import logging
from pathlib import Path

import pytest

from skill_activation.config import SkillActivationConfig
from skill_activation.types import SkillRule, TriggerSpec


@pytest.fixture
def valid_config_data() -> dict:
    """Valid configuration data."""
    return {
        "skills": {
            "python-domain-types": {
                "enforcement": "suggest",
                "priority": "high",
                "triggers": {
                    "UserPromptSubmit": {
                        "keywords": ["dataclass", "frozen"],
                        "intent_patterns": ["create.*dataclass"],
                    },
                    "FilesChanged": {
                        "path_patterns": ["src/**/*.py"],
                        "content_patterns": ["@dataclass"],
                    },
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


# --- SkillActivationConfig tests ---


def test_config_skill_name_injection(valid_config_data: dict) -> None:
    """Inject skill_name from dict keys."""
    config = SkillActivationConfig(**valid_config_data)

    skill = config.skills["python-domain-types"]
    assert skill.skill_name == "python-domain-types"


def test_config_trigger_transformation(valid_config_data: dict) -> None:
    """Transform triggers to TriggerSpec with frozensets."""
    config = SkillActivationConfig(**valid_config_data)

    skill = config.skills["python-domain-types"]
    trigger = skill.triggers["UserPromptSubmit"]

    assert isinstance(trigger, TriggerSpec)
    assert isinstance(trigger.patterns["keywords"], frozenset)
    assert "dataclass" in trigger.patterns["keywords"]


def test_config_validate_regex_patterns() -> None:
    """Validate regex patterns compile successfully."""
    invalid_config = {
        "skills": {
            "test-skill": {
                "enforcement": "suggest",
                "priority": "medium",
                "triggers": {
                    "UserPromptSubmit": {
                        "intent_patterns": ["[invalid"],
                    },
                },
            }
        }
    }

    with pytest.raises(ValueError, match="Invalid regex"):
        SkillActivationConfig(**invalid_config)


def test_config_default_log_level(valid_config_data: dict) -> None:
    """Default log level is ERROR."""
    config = SkillActivationConfig(**valid_config_data)

    assert config.log_level == "ERROR"


def test_config_log_level_from_env(
    valid_config_data: dict, monkeypatch: pytest.MonkeyPatch
) -> None:
    """Load log level from environment variable."""
    monkeypatch.setenv("SKILL_ACTIVATION_LOG_LEVEL", "DEBUG")

    config = SkillActivationConfig(**valid_config_data)

    assert config.log_level == "DEBUG"


def test_config_configure_logging(valid_config_data: dict) -> None:
    """Configure logging based on settings."""
    config = SkillActivationConfig(**valid_config_data, log_level="DEBUG")

    config.configure_logging()

    logger = logging.getLogger("test")
    assert logger.getEffectiveLevel() == logging.DEBUG


# --- SkillRule tests ---


def test_skill_rule_valid() -> None:
    """Create valid SkillRule."""
    rule = SkillRule(
        skill_name="test-skill",
        enforcement="suggest",
        priority="high",
        triggers={
            "UserPromptSubmit": TriggerSpec(
                patterns={
                    "keywords": frozenset({"test"}),
                }
            ),
        },
    )

    assert rule.skill_name == "test-skill"
    assert rule.enforcement == "suggest"
    assert rule.priority == "high"


def test_skill_rule_default_enforcement() -> None:
    """Default enforcement is suggest."""
    rule = SkillRule(skill_name="test-skill")

    assert rule.enforcement == "suggest"


def test_skill_rule_default_priority() -> None:
    """Default priority is medium."""
    rule = SkillRule(skill_name="test-skill")

    assert rule.priority == "medium"


def test_skill_rule_empty_name_rejected() -> None:
    """Reject empty skill name."""
    with pytest.raises(ValueError):
        SkillRule(skill_name="")


# --- load_skill_rules tests ---


def test_load_skill_rules_returns_skill_rule_set(valid_config_data: dict) -> None:
    """Return SkillRuleSet (dict of SkillRule)."""
    config = SkillActivationConfig(**valid_config_data)
    rules = config.skills

    assert isinstance(rules, dict)
    for skill_name, rule in rules.items():
        assert isinstance(skill_name, str)
        assert isinstance(rule, SkillRule)
        assert rule.skill_name == skill_name


# --- TriggerSpec tests ---


def test_trigger_spec_defaults() -> None:
    """TriggerSpec has empty defaults."""
    trigger = TriggerSpec()

    assert trigger.patterns == {}


def test_trigger_spec_with_patterns() -> None:
    """TriggerSpec with patterns."""
    trigger = TriggerSpec(
        patterns={
            "keywords": frozenset({"test", "foo"}),
            "intent_patterns": frozenset({"create.*"}),
        }
    )

    assert "keywords" in trigger.patterns
    assert "test" in trigger.patterns["keywords"]


def test_trigger_spec_immutable() -> None:
    """TriggerSpec is frozen (immutable)."""
    trigger = TriggerSpec(patterns={"keywords": frozenset({"test"})})

    with pytest.raises(Exception):
        trigger.patterns = {}  # type: ignore
