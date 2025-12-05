"""Skill auto-activation system for Claude Code.

This package provides automatic skill activation based on prompt analysis
and file content inspection. Following STYLE.md principles: type-driven,
composition-first, parse-don't-validate.

Public API:
    - configure_logging: Configure logging from environment/config
    - load_skill_rules: Load configuration from JSON
    - analyze_prompt: Analyze user prompt for skill matches
    - analyze_files: Analyze edited files for skill matches
    - format_injection: Format matches for prompt injection
    - format_reminder: Format matches for gentle reminders
    - SkillMatch: Result type for matches
    - SkillRuleSet: Type alias for skill rules dict
"""

from __future__ import annotations

from skill_activation.analyzers import analyze_files, analyze_prompt
from skill_activation.config import SkillActivationConfig, load_skill_rules
from skill_activation.formatters import format_injection, format_reminder
from skill_activation.types import SkillMatch, SkillRuleSet


def configure_logging() -> None:
    """Configure logging based on environment variables.

    Reads SKILL_ACTIVATION_LOG_LEVEL from environment (defaults to ERROR).
    """
    config = SkillActivationConfig()
    config.configure_logging()


__all__ = [
    "configure_logging",
    "load_skill_rules",
    "analyze_prompt",
    "analyze_files",
    "format_injection",
    "format_reminder",
    "SkillMatch",
    "SkillRuleSet",
]
