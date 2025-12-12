"""Configuration loading for dispatch system.

Loads rules from rules.json and provides logging configuration.
"""

from __future__ import annotations

import json
import logging
import os
from functools import lru_cache
from pathlib import Path
from typing import Any

from dispatch.types import (
    Action,
    BlockAction,
    FilesChangedTrigger,
    HookEvent,
    InjectContextAction,
    OutputMissingTrigger,
    RemindAction,
    Rule,
    RuleSet,
    SkillInvokedTrigger,
    SuggestSkillAction,
    TodoStateTrigger,
    ToolResultTrigger,
    TriggerSpec,
)

logger = logging.getLogger(__name__)

RULES_PATH = Path(__file__).parent.parent / "rules.json"


def configure_logging() -> None:
    """Configure logging from environment."""
    level_name = os.environ.get("DISPATCH_LOG_LEVEL", "ERROR")
    level = getattr(logging, level_name.upper(), logging.ERROR)

    logging.basicConfig(
        level=level,
        format="%(levelname)s: %(name)s: %(message)s",
        stream=__import__("sys").stderr,
    )


def _parse_action(action_data: dict[str, Any]) -> Action:
    """Parse action from JSON data."""
    action_type = action_data.get("type", "suggest_skill")

    if action_type == "suggest_skill":
        return SuggestSkillAction(
            skill=action_data.get("skill", ""),
            reason=action_data.get("reason", ""),
        )
    elif action_type == "remind":
        return RemindAction(message=action_data.get("message", ""))
    elif action_type == "block":
        return BlockAction(reason=action_data.get("reason", ""))
    elif action_type == "inject_context":
        return InjectContextAction(context=action_data.get("context", ""))
    else:
        logger.warning("Unknown action type: %s, defaulting to suggest_skill", action_type)
        return SuggestSkillAction(
            skill=action_data.get("skill", "unknown"),
            reason=action_data.get("reason", ""),
        )


def _parse_trigger(trigger_data: dict[str, Any]) -> TriggerSpec:
    """Parse trigger spec from JSON data."""
    patterns: dict[str, frozenset[str]] = {}

    # Extract pattern fields
    for field in ["keywords", "intent_patterns", "description_patterns", "agent_types"]:
        if field in trigger_data:
            value = trigger_data[field]
            if isinstance(value, list):
                patterns[field] = frozenset(value)
            elif isinstance(value, str):
                patterns[field] = frozenset([value])

    # Parse specialized triggers
    tool_result = ToolResultTrigger()
    if "tool_result" in trigger_data:
        tr_data = trigger_data["tool_result"]
        tool_name = tr_data.get("tool_name", [])
        if isinstance(tool_name, str):
            tool_name = [tool_name]
        tool_result = ToolResultTrigger(
            tool_name=frozenset(tool_name),
            parameter_patterns={
                k: frozenset(v) if isinstance(v, list) else frozenset([v])
                for k, v in tr_data.get("parameter_patterns", {}).items()
            },
        )

    todo_state = TodoStateTrigger()
    if "todo_state" in trigger_data:
        ts_data = trigger_data["todo_state"]
        todo_state = TodoStateTrigger(
            any_completed=ts_data.get("any_completed", False),
            all_completed=ts_data.get("all_completed", False),
        )

    skill_invoked = SkillInvokedTrigger()
    if "skill_invoked" in trigger_data:
        si_data = trigger_data["skill_invoked"]
        skill_invoked = SkillInvokedTrigger(skill=si_data.get("skill", ""))

    output_missing = OutputMissingTrigger()
    if "output_missing" in trigger_data:
        om_data = trigger_data["output_missing"]
        required = om_data.get("required_patterns", [])
        if isinstance(required, str):
            required = [required]
        output_missing = OutputMissingTrigger(required_patterns=frozenset(required))

    files_changed = FilesChangedTrigger()
    if "files_changed" in trigger_data:
        fc_data = trigger_data["files_changed"]
        path_patterns = fc_data.get("path_patterns", [])
        content_patterns = fc_data.get("content_patterns", [])
        if isinstance(path_patterns, str):
            path_patterns = [path_patterns]
        if isinstance(content_patterns, str):
            content_patterns = [content_patterns]
        files_changed = FilesChangedTrigger(
            path_patterns=frozenset(path_patterns),
            content_patterns=frozenset(content_patterns),
        )

    return TriggerSpec(
        patterns=patterns,
        tool_result=tool_result,
        todo_state=todo_state,
        skill_invoked=skill_invoked,
        output_missing=output_missing,
        files_changed=files_changed,
    )


def _parse_rule(name: str, rule_data: dict[str, Any]) -> Rule:
    """Parse a single rule from JSON data."""
    action = _parse_action(rule_data.get("action", {}))

    triggers: dict[HookEvent, TriggerSpec] = {}
    for hook_event, trigger_data in rule_data.get("triggers", {}).items():
        if hook_event in ("UserPromptSubmit", "Stop", "SubagentStop"):
            triggers[hook_event] = _parse_trigger(trigger_data)

    return Rule(
        name=name,
        priority=rule_data.get("priority", "medium"),
        action=action,
        triggers=triggers,
    )


@lru_cache(maxsize=1)
def load_rules() -> RuleSet:
    """Load rules from rules.json.

    Caches the result for performance.
    """
    if not RULES_PATH.exists():
        logger.warning("Rules file not found: %s", RULES_PATH)
        return {}

    try:
        with open(RULES_PATH, encoding="utf-8") as f:
            data = json.load(f)
    except json.JSONDecodeError as e:
        logger.error("Failed to parse rules.json: %s", e)
        return {}

    rules_data = data.get("rules", {})
    rules: RuleSet = {}

    for name, rule_data in rules_data.items():
        try:
            rules[name] = _parse_rule(name, rule_data)
        except Exception as e:
            logger.error("Failed to parse rule %s: %s", name, e)

    logger.debug("Loaded %d rules from %s", len(rules), RULES_PATH)
    return rules


def clear_rules_cache() -> None:
    """Clear the rules cache (useful for testing)."""
    load_rules.cache_clear()
