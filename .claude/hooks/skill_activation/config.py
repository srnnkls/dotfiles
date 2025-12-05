"""Configuration loading with pydantic-settings.

Uses pydantic-settings JsonConfigSettingsSource to automatically load
from fixed config file location. Parse-don't-validate pattern.
"""

from __future__ import annotations

import re
import logging
from pathlib import Path
from typing import Any

from pydantic import Field, model_validator
from pydantic_settings import (
    BaseSettings,
    JsonConfigSettingsSource,
    PydanticBaseSettingsSource,
    SettingsConfigDict,
)

from skill_activation.types import SkillRule, SkillRuleSet

_CONFIG_PATH = Path(__file__).parent.parent / "skill-rules.json"


class SkillActivationConfig(BaseSettings):
    """Configuration for skill activation system.

    Uses pydantic-settings JsonConfigSettingsSource to automatically
    load from skill-rules.json. Additional settings loaded from environment.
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
    def inject_skill_names(cls, data: Any) -> Any:
        """Inject skill_name from dict keys into each SkillRule.

        Transforms:
            {"skills": {"python-domain-types": {...}, ...}}
        Into:
            {"skills": {"python-domain-types": {"skill_name": "python-domain-types", ...}, ...}}
        """
        if isinstance(data, dict) and "skills" in data:
            skills_data = data["skills"]
            if isinstance(skills_data, dict):
                # Inject skill_name into each rule
                for skill_name, rule_data in skills_data.items():
                    if isinstance(rule_data, dict):
                        rule_data["skill_name"] = skill_name

        return data

    @model_validator(mode="after")
    def validate_regex_patterns(self) -> SkillActivationConfig:
        """Validate that all regex patterns compile successfully."""
        for skill_name, rule in self.skills.items():
            # Validate intent_patterns
            for pattern in rule.prompt_triggers.intent_patterns:
                try:
                    re.compile(pattern)
                except re.error as e:
                    raise ValueError(
                        f"Invalid regex in '{skill_name}' intent_patterns: '{pattern}' - {e}"
                    ) from e

            # Validate content_patterns
            for pattern in rule.file_triggers.content_patterns:
                try:
                    re.compile(pattern)
                except re.error as e:
                    raise ValueError(
                        f"Invalid regex in '{skill_name}' content_patterns: '{pattern}' - {e}"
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
        """Customize settings sources to use JsonConfigSettingsSource.

        Priority order:
        1. init_settings (constructor arguments - highest priority for tests)
        2. env_settings (environment variables)
        3. JsonConfigSettingsSource (loads from json_file in model_config)
        """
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

    Uses pydantic-settings to automatically load from skill-rules.json
    in the current directory.

    Returns:
        Dictionary mapping skill names to validated SkillRule objects.

    Raises:
        Exception: If file not found, invalid JSON, or validation fails.
    """
    config = SkillActivationConfig()
    return config.skills
