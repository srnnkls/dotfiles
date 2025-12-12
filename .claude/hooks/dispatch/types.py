"""Domain types for declarative hook dispatch system.

All types are immutable (frozen dataclasses) following Python best practices.
Pydantic dataclasses used at boundaries for validation, plain frozen dataclasses
for internal types.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal

from pydantic import Field
from pydantic.dataclasses import dataclass as pydantic_dataclass

Priority = Literal["high", "medium", "low"]

HookEvent = Literal["UserPromptSubmit", "Stop", "SubagentStop"]

HookContext = dict[str, Any]


@pydantic_dataclass(frozen=True, kw_only=True)
class ToolResultTrigger:
    """Trigger matching tool execution results.

    Fires when a specific tool was used with matching parameters.
    Used in Stop hook to detect workflow transitions.

    Attributes:
        tool_name: Set of tool names to match against.
        parameter_patterns: Dict mapping parameter names to pattern sets.
    """

    tool_name: frozenset[str] = Field(default=frozenset())
    parameter_patterns: dict[str, frozenset[str]] = Field(default_factory=dict)

    def is_active(self) -> bool:
        return bool(self.tool_name)


@pydantic_dataclass(frozen=True, kw_only=True)
class TodoStateTrigger:
    """Trigger matching todo completion state.

    Fires based on whether any or all todos are completed.
    Used in Stop hook to detect workflow transitions.

    Attributes:
        any_completed: Fire if any todo was completed.
        all_completed: Fire if all todos are completed.
    """

    any_completed: bool = False
    all_completed: bool = False

    def is_active(self) -> bool:
        return self.any_completed or self.all_completed


@pydantic_dataclass(frozen=True, kw_only=True)
class SkillInvokedTrigger:
    """Trigger matching skill invocation.

    Fires when a specific skill was invoked.
    Used in Stop hook to suggest follow-up workflows.

    Attributes:
        skill: Name of the skill to match (empty means inactive).
    """

    skill: str = ""

    def is_active(self) -> bool:
        return bool(self.skill)


@pydantic_dataclass(frozen=True, kw_only=True)
class OutputMissingTrigger:
    """Trigger when required patterns are missing from output.

    Fires when ALL required patterns are absent from the output.
    Used in SubagentStop hook for TDD verification.

    Attributes:
        required_patterns: Patterns that must all be present (fires when missing).
    """

    required_patterns: frozenset[str] = Field(default=frozenset())

    def is_active(self) -> bool:
        return bool(self.required_patterns)


@pydantic_dataclass(frozen=True, kw_only=True)
class FilesChangedTrigger:
    """Trigger matching file changes.

    Fires when files matching path patterns contain matching content patterns.
    Used for file-based activation rules.

    Attributes:
        path_patterns: Glob patterns for file paths.
        content_patterns: Regex patterns for file content.
    """

    path_patterns: frozenset[str] = Field(default=frozenset())
    content_patterns: frozenset[str] = Field(default=frozenset())

    def is_active(self) -> bool:
        return bool(self.path_patterns or self.content_patterns)


@pydantic_dataclass(frozen=True, kw_only=True)
class TriggerSpec:
    """Generic trigger spec - fields depend on hook type.

    Each hook defines what fields its triggers can match against.
    Field names map to pattern sets that are matched using the
    appropriate matcher from the registry.

    Example for UserPromptSubmit:
        patterns = {
            "keywords": frozenset(["test", "implement"]),
            "intent_patterns": frozenset([r"add.*feature"]),
        }

    Example for Stop:
        patterns = {
            "tool_name": frozenset(["SlashCommand"]),
        }
    """

    patterns: dict[str, frozenset[str]] = Field(default_factory=dict)
    tool_result: ToolResultTrigger = Field(default_factory=ToolResultTrigger)
    todo_state: TodoStateTrigger = Field(default_factory=TodoStateTrigger)
    skill_invoked: SkillInvokedTrigger = Field(default_factory=SkillInvokedTrigger)
    output_missing: OutputMissingTrigger = Field(default_factory=OutputMissingTrigger)
    files_changed: FilesChangedTrigger = Field(default_factory=FilesChangedTrigger)


@pydantic_dataclass(frozen=True, kw_only=True)
class SuggestSkillAction:
    """Action to suggest invoking a skill.

    Attributes:
        type: Discriminator for action type.
        skill: Name of the skill to suggest.
        reason: Human-readable explanation of why (optional).
    """

    skill: str = Field(min_length=1)
    reason: str = ""

    @property
    def type(self) -> Literal["suggest_skill"]:
        return "suggest_skill"


@pydantic_dataclass(frozen=True, kw_only=True)
class RemindAction:
    """Action to show a gentle reminder.

    Attributes:
        type: Discriminator for action type.
        message: Message to display to user.
    """

    message: str = Field(min_length=1)

    @property
    def type(self) -> Literal["remind"]:
        return "remind"


@pydantic_dataclass(frozen=True, kw_only=True)
class BlockAction:
    """Action to block completion with error.

    Attributes:
        type: Discriminator for action type.
        reason: Human-readable explanation of why blocked.
    """

    reason: str = Field(min_length=1)

    @property
    def type(self) -> Literal["block"]:
        return "block"


@pydantic_dataclass(frozen=True, kw_only=True)
class InjectContextAction:
    """Action to inject context into prompt.

    Attributes:
        type: Discriminator for action type.
        context: Context text to inject.
    """

    context: str = Field(min_length=1)

    @property
    def type(self) -> Literal["inject_context"]:
        return "inject_context"


Action = SuggestSkillAction | RemindAction | BlockAction | InjectContextAction


@pydantic_dataclass(frozen=True, kw_only=True)
class Rule:
    """Complete configuration for a dispatch rule.

    Rules are organized by hook event, allowing the same action
    to be triggered by different hooks with different criteria.

    Attributes:
        name: Unique identifier for this rule.
        priority: Display priority for sorting.
        action: Action to execute when rule matches.
        triggers: Hook-specific trigger specifications.
    """

    name: str = Field(min_length=1)
    priority: Priority = "medium"
    action: Action
    triggers: dict[HookEvent, TriggerSpec] = Field(default_factory=dict)


@dataclass(frozen=True, kw_only=True)
class Match:
    """Result of matching analysis indicating which rule matched and why.

    Plain dataclass (not Pydantic) as this is an internal type,
    not used at boundaries.

    Attributes:
        rule_name: Which rule matched.
        priority: Priority for ordering.
        action: Action to execute.
        matched_patterns: Specific patterns that triggered (for debugging).
    """

    rule_name: str
    priority: Priority
    action: Action
    matched_patterns: frozenset[str]


RuleSet = dict[str, Rule]
