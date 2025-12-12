"""Declarative hook dispatch system for Claude Code.

General-purpose hook dispatch driven by declarative rules.
Outcome-agnostic: supports skill suggestions, reminders, blocks, context injection.

Public API:
    - configure_logging: Configure logging from environment
    - load_rules: Load rules from JSON config
    - dispatch: Main entry point for hook dispatch
    - Rule, Match, Action types
    - HookEvent, HookContext type aliases
"""

from __future__ import annotations

from dispatch.config import configure_logging, load_rules
from dispatch.dispatcher import dispatch

from dispatch.types import (
    Action,
    BlockAction,
    HookContext,
    HookEvent,
    InjectContextAction,
    Match,
    Priority,
    RemindAction,
    Rule,
    RuleSet,
    SuggestSkillAction,
)

__all__ = [
    "configure_logging",
    "load_rules",
    "dispatch",
    "Rule",
    "Match",
    "Action",
    "SuggestSkillAction",
    "RemindAction",
    "BlockAction",
    "InjectContextAction",
    "HookEvent",
    "HookContext",
    "Priority",
    "RuleSet",
]
