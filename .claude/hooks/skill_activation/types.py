"""Domain types for skill activation system.

All types are immutable (frozen dataclasses) following STYLE.md principles.
Pydantic dataclasses used at boundaries for validation, plain frozen dataclasses
for internal types.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

from pydantic import Field
from pydantic.dataclasses import dataclass as pydantic_dataclass

# Type aliases for clarity
Priority = Literal["high", "medium", "low"]
Enforcement = Literal["suggest", "require"]


@pydantic_dataclass(frozen=True, kw_only=True)
class PromptTrigger:
    """Triggers based on user prompt content.

    Attributes:
        keywords: Keywords to match (case-insensitive word matching).
        intent_patterns: Regex patterns for intent detection.
    """

    keywords: frozenset[str] = Field(default_factory=frozenset)
    intent_patterns: frozenset[str] = Field(default_factory=frozenset)


@pydantic_dataclass(frozen=True, kw_only=True)
class FileTrigger:
    """Triggers based on file paths or content.

    Attributes:
        path_patterns: Glob patterns for file paths (e.g., 'src/**/types.py').
        content_patterns: Regex patterns for file content inspection.
    """

    path_patterns: frozenset[str] = Field(default_factory=frozenset)
    content_patterns: frozenset[str] = Field(default_factory=frozenset)


@pydantic_dataclass(frozen=True, kw_only=True)
class SkillRule:
    """Complete configuration for a skill's activation rules.

    Invariants:
        - skill_name must be non-empty
        - At least one trigger type should have non-empty patterns

    Attributes:
        skill_name: Name of the skill (matches .claude/skills/* directory).
        enforcement: How strongly to recommend ('suggest' or 'require').
        priority: Display priority for sorting suggestions.
        prompt_triggers: Triggers based on user prompt.
        file_triggers: Triggers based on edited files.
    """

    skill_name: str = Field(min_length=1)
    enforcement: Enforcement = "suggest"
    priority: Priority = "medium"
    prompt_triggers: PromptTrigger = Field(default_factory=PromptTrigger)
    file_triggers: FileTrigger = Field(default_factory=FileTrigger)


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
