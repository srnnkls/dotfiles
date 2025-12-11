"""Domain types for skill activation system.

All types are immutable (frozen dataclasses) following STYLE.md principles.
Pydantic dataclasses used at boundaries for validation, plain frozen dataclasses
for internal types.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal

from pydantic import Field
from pydantic.dataclasses import dataclass as pydantic_dataclass

Priority = Literal["high", "medium", "low"]
Enforcement = Literal["suggest", "require"]

HookEvent = Literal[
    "UserPromptSubmit",
    "SubagentStop",
    "PostToolUse",
    "PreToolUse",
    "NotificationReceived",
]

HookContext = dict[str, Any]


@pydantic_dataclass(frozen=True, kw_only=True)
class TriggerSpec:
    """Generic trigger spec - fields depend on hook type.

    Each hook defines what fields its triggers can match against.
    Field names map to pattern sets that are matched using the
    appropriate FieldMatcher from the registry.

    Example for UserPromptSubmit:
        patterns = {
            "keywords": frozenset(["test", "implement"]),
            "intent_patterns": frozenset([r"add.*feature"]),
        }

    Example for SubagentStop:
        patterns = {
            "description_patterns": frozenset(["implement"]),
            "agent_types": frozenset(["task-implementer"]),
        }
    """

    patterns: dict[str, frozenset[str]] = Field(default_factory=dict)


@pydantic_dataclass(frozen=True, kw_only=True)
class SkillRule:
    """Complete configuration for a skill's activation rules.

    Triggers are organized by hook event, allowing the same skill
    to be activated by different hooks with different criteria.

    Attributes:
        skill_name: Name of the skill (matches .claude/skills/* directory).
        enforcement: How strongly to recommend ('suggest' or 'require').
        priority: Display priority for sorting suggestions.
        triggers: Hook-specific trigger specifications.
    """

    skill_name: str = Field(min_length=1)
    enforcement: Enforcement = "suggest"
    priority: Priority = "medium"
    triggers: dict[str, TriggerSpec] = Field(default_factory=dict)


@dataclass(frozen=True, kw_only=True)
class SkillMatch:
    """Result of matching analysis indicating which skill matched and why.

    Plain dataclass (not Pydantic) as this is an internal type,
    not used at boundaries.

    Attributes:
        skill_name: Which skill matched.
        priority: Priority for display ordering.
        reason: Human-readable explanation of why it matched.
        matched_patterns: Specific patterns that triggered (for debugging).
    """

    skill_name: str
    priority: Priority
    reason: str
    matched_patterns: frozenset[str]


# Type alias for collection of skill rules
type SkillRuleSet = dict[str, SkillRule]
