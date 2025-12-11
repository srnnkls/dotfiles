"""Skill auto-activation system for Claude Code.

This package provides automatic skill activation based on hook context
analysis. Following STYLE.md principles: type-driven, composition-first,
parse-don't-validate.

Public API:
    - configure_logging: Configure logging from environment/config
    - load_skill_rules: Load configuration from JSON
    - analyze_hook: Main entry point for hook-based analysis
    - analyze_prompt: Convenience wrapper for UserPromptSubmit
    - analyze_files: Legacy file analysis (use FilesChanged hook)
    - format_injection: Format matches for prompt injection
    - format_reminder: Format matches for gentle reminders
    - SkillMatch: Result type for matches
    - SkillRuleSet: Type alias for skill rules dict
    - HookEvent: Literal type for hook event names
    - HookContext: Type alias for hook context dict
"""

from __future__ import annotations

from skill_activation.analyzers import analyze_files, analyze_hook, analyze_prompt
from skill_activation.config import configure_logging, load_skill_rules
from skill_activation.formatters import format_injection, format_reminder
from skill_activation.types import HookContext, HookEvent, SkillMatch, SkillRuleSet

__all__ = [
    "configure_logging",
    "load_skill_rules",
    "analyze_hook",
    "analyze_prompt",
    "analyze_files",
    "format_injection",
    "format_reminder",
    "SkillMatch",
    "SkillRuleSet",
    "HookEvent",
    "HookContext",
]
