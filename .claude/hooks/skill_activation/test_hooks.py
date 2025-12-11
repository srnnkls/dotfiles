"""Tests for hook-specific analysis and integration.

Tests cover:
- SubagentStop hook analysis
- match_trigger function with various field matchers
- Integration with real skill-rules.json config
"""

from __future__ import annotations

import pytest

from skill_activation.analyzers import analyze_hook
from skill_activation.matchers import match_trigger
from skill_activation.types import (
    SkillRule,
    SkillRuleSet,
    TriggerSpec,
)


# --- match_trigger tests ---


def test_match_trigger_keyword_matching() -> None:
    """Match keywords field with word boundary matching."""
    trigger = TriggerSpec(patterns={"keywords": frozenset({"test", "implement"})})
    context = {"keywords": "let's implement a test"}

    matched = match_trigger(trigger, context)

    assert "test" in matched
    assert "implement" in matched


def test_match_trigger_intent_pattern_matching() -> None:
    """Match intent_patterns field with regex."""
    trigger = TriggerSpec(
        patterns={"intent_patterns": frozenset({"create.*feature", "add.*test"})}
    )
    context = {"intent_patterns": "create a new feature"}

    matched = match_trigger(trigger, context)

    assert "create.*feature" in matched


def test_match_trigger_exact_matching_agent_types() -> None:
    """Match agent_types field with exact matching."""
    trigger = TriggerSpec(
        patterns={"agent_types": frozenset({"task-implementer", "task-tester"})}
    )
    context = {"agent_types": "task-implementer"}

    matched = match_trigger(trigger, context)

    assert "task-implementer" in matched


def test_match_trigger_multiple_fields_or_semantics() -> None:
    """Multiple field matches use OR semantics."""
    trigger = TriggerSpec(
        patterns={
            "keywords": frozenset({"dataclass"}),
            "intent_patterns": frozenset({"create.*type"}),
        }
    )
    context = {
        "keywords": "dataclass example",
        "intent_patterns": "create a type",
    }

    matched = match_trigger(trigger, context)

    assert "dataclass" in matched
    assert "create.*type" in matched


def test_match_trigger_missing_context_field() -> None:
    """Skip fields not present in context."""
    trigger = TriggerSpec(
        patterns={
            "keywords": frozenset({"test"}),
            "agent_types": frozenset({"implementer"}),
        }
    )
    context = {"keywords": "test this"}

    matched = match_trigger(trigger, context)

    assert "test" in matched
    assert len(matched) == 1


def test_match_trigger_empty_patterns() -> None:
    """Skip empty pattern sets."""
    trigger = TriggerSpec(
        patterns={
            "keywords": frozenset(),
            "intent_patterns": frozenset({"test.*"}),
        }
    )
    context = {
        "keywords": "anything",
        "intent_patterns": "test this",
    }

    matched = match_trigger(trigger, context)

    assert "test.*" in matched
    assert len(matched) == 1


def test_match_trigger_unknown_field_skipped() -> None:
    """Unknown field names are skipped without error."""
    trigger = TriggerSpec(
        patterns={
            "unknown_field": frozenset({"value"}),
            "keywords": frozenset({"test"}),
        }
    )
    context = {
        "unknown_field": "value",
        "keywords": "test",
    }

    matched = match_trigger(trigger, context)

    assert "test" in matched
    assert "value" not in matched


# --- SubagentStop hook tests ---


@pytest.fixture
def subagent_rules() -> SkillRuleSet:
    """Rules with SubagentStop triggers."""
    return {
        "spec-update": SkillRule(
            skill_name="spec-update",
            priority="low",
            triggers={
                "SubagentStop": TriggerSpec(
                    patterns={
                        "description_patterns": frozenset(
                            {"implement", "task-implementer"}
                        ),
                        "agent_types": frozenset({"task-implementer"}),
                    }
                ),
            },
        ),
        "code-review": SkillRule(
            skill_name="code-review",
            priority="medium",
            triggers={
                "SubagentStop": TriggerSpec(
                    patterns={
                        "description_patterns": frozenset({"complete", "done"}),
                    }
                ),
            },
        ),
    }


def test_subagent_stop_match_by_description_pattern(
    subagent_rules: SkillRuleSet,
) -> None:
    """Match SubagentStop by description pattern."""
    context = {
        "description": "Implement Task 1: Add user auth",
        "description_patterns": "Implement Task 1: Add user auth",
        "agent_type": "general-purpose",
        "agent_types": "general-purpose",
    }

    matches = analyze_hook("SubagentStop", context, subagent_rules)

    skill_names = {m.skill_name for m in matches}
    assert "spec-update" in skill_names


def test_subagent_stop_match_by_agent_type(subagent_rules: SkillRuleSet) -> None:
    """Match SubagentStop by agent type."""
    context = {
        "description": "Some task",
        "description_patterns": "Some task",
        "agent_type": "task-implementer",
        "agent_types": "task-implementer",
    }

    matches = analyze_hook("SubagentStop", context, subagent_rules)

    skill_names = {m.skill_name for m in matches}
    assert "spec-update" in skill_names


def test_subagent_stop_no_match_for_unrelated(subagent_rules: SkillRuleSet) -> None:
    """No match for unrelated subagent."""
    context = {
        "description": "Explore codebase",
        "description_patterns": "Explore codebase",
        "agent_type": "explore",
        "agent_types": "explore",
    }

    matches = analyze_hook("SubagentStop", context, subagent_rules)

    assert matches == []


# --- Integration tests with real config ---


def test_integration_load_real_config() -> None:
    """Load and validate real config file."""
    from skill_activation.config import load_skill_rules

    rules = load_skill_rules()

    assert len(rules) > 0
    assert "spec-validate" in rules or "code-debug" in rules


def test_integration_analyze_prompt_with_real_rules() -> None:
    """Analyze prompt with real skill rules."""
    from skill_activation.analyzers import analyze_prompt
    from skill_activation.config import load_skill_rules

    rules = load_skill_rules()

    matches = analyze_prompt("debug this bug in the code", rules)

    skill_names = {m.skill_name for m in matches}
    assert "code-debug" in skill_names


def test_integration_analyze_subagent_stop_with_real_rules() -> None:
    """Analyze SubagentStop with real skill rules."""
    from skill_activation.config import load_skill_rules

    rules = load_skill_rules()

    context = {
        "description": "Implement feature X",
        "description_patterns": "Implement feature X",
        "agent_type": "task-implementer",
        "agent_types": "task-implementer",
    }

    matches = analyze_hook("SubagentStop", context, rules)

    skill_names = {m.skill_name for m in matches}
    assert "spec-update" in skill_names
