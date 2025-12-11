"""Configuration loading with pydantic-settings.

Uses pydantic-settings JsonConfigSettingsSource to automatically load
from fixed config file location. Parse-don't-validate pattern.
"""

from __future__ import annotations

import logging
import re
from pathlib import Path
from typing import Any

from pydantic import Field, model_validator
from pydantic_settings import (
    BaseSettings,
    JsonConfigSettingsSource,
    PydanticBaseSettingsSource,
    SettingsConfigDict,
)

from skill_activation.types import SkillRule, SkillRuleSet, TriggerSpec

_CONFIG_PATH = Path(__file__).parent.parent / "skill-rules.json"

# Fields that contain regex patterns
REGEX_FIELDS = {"intent_patterns", "description_patterns", "output_patterns", "content_patterns"}


class SkillActivationConfig(BaseSettings):
    """Configuration for skill activation system.

    Uses pydantic-settings JsonConfigSettingsSource to automatically
    load from skill-rules.json.
    """

    model_config = SettingsConfigDict(
        extra="forbid",
        json_file=str(_CONFIG_PATH),
        json_file_encoding="utf-8",
        env_prefix="SKILL_ACTIVATION_",
    )

    skills: dict[str, SkillRule] = Field(
        default_factory=dict,
        description="Mapping of skill names to their activation rules",
    )

    log_level: str = Field(
        default="ERROR",
        description="Logging level (DEBUG, INFO, WARNING, ERROR, CRITICAL)",
    )

    @model_validator(mode="before")
    @classmethod
    def transform_skill_rules(cls, data: Any) -> Any:
        """Transform skill rules from JSON to internal format.

        - Injects skill_name from dict keys
        - Converts trigger patterns to frozensets
        """
        if not isinstance(data, dict) or "skills" not in data:
            return data

        skills_data = data["skills"]
        if not isinstance(skills_data, dict):
            return data

        for skill_name, rule_data in skills_data.items():
            if not isinstance(rule_data, dict):
                continue

            rule_data["skill_name"] = skill_name

            triggers = rule_data.get("triggers", {})
            if not isinstance(triggers, dict):
                continue

            transformed_triggers = {}
            for hook_event, trigger_data in triggers.items():
                if not isinstance(trigger_data, dict):
                    continue

                patterns = {}
                for field_name, field_patterns in trigger_data.items():
                    if isinstance(field_patterns, list):
                        patterns[field_name] = frozenset(field_patterns)
                    elif isinstance(field_patterns, set | frozenset):
                        patterns[field_name] = frozenset(field_patterns)

                transformed_triggers[hook_event] = TriggerSpec(patterns=patterns)

            rule_data["triggers"] = transformed_triggers

        return data

    @model_validator(mode="after")
    def validate_regex_patterns(self) -> SkillActivationConfig:
        """Validate that all regex patterns compile successfully."""
        for skill_name, rule in self.skills.items():
            for hook_event, trigger in rule.triggers.items():
                for field_name, patterns in trigger.patterns.items():
                    if field_name not in REGEX_FIELDS:
                        continue

                    for pattern in patterns:
                        try:
                            re.compile(pattern)
                        except re.error as e:
                            raise ValueError(
                                f"Invalid regex in '{skill_name}' "
                                f"triggers.{hook_event}.{field_name}: '{pattern}' - {e}"
                            ) from e

        if not self.skills:
            raise ValueError("Configuration must have at least one skill")

        return self

    @classmethod
    def settings_customise_sources(
        cls,
        settings_cls: type[BaseSettings],
        init_settings: PydanticBaseSettingsSource,
        env_settings: PydanticBaseSettingsSource,
        dotenv_settings: PydanticBaseSettingsSource,
        file_secret_settings: PydanticBaseSettingsSource,
    ) -> tuple[PydanticBaseSettingsSource, ...]:
        """Customize settings sources to use JsonConfigSettingsSource."""
        return (
            init_settings,
            env_settings,
            JsonConfigSettingsSource(settings_cls),
        )

    def configure_logging(self) -> None:
        """Configure logging based on config settings."""
        level = getattr(logging, self.log_level.upper(), logging.ERROR)
        logging.basicConfig(
            level=level,
            format="[%(levelname)s %(name)s] %(message)s",
            stream=__import__("sys").stderr,
            force=True,
        )


def load_skill_rules() -> SkillRuleSet:
    """Load skill rules from JSON configuration file.

    Returns:
        Dictionary mapping skill names to validated SkillRule objects.

    Raises:
        Exception: If file not found, invalid JSON, or validation fails.
    """
    config = SkillActivationConfig()
    return config.skills


def configure_logging() -> None:
    """Configure logging from environment variable."""
    config = SkillActivationConfig()
    config.configure_logging()
