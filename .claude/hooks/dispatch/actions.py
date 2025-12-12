"""Action handlers for different action types.

Pure functions that format actions into appropriate output for each hook type.
"""

from __future__ import annotations

from typing import Sequence

from dispatch.types import (
    Action,
    BlockAction,
    InjectContextAction,
    Match,
    RemindAction,
    SuggestSkillAction,
)


def format_skill_suggestions(matches: Sequence[Match]) -> str:
    """Format skill suggestions for prompt injection."""
    skill_matches = [
        m for m in matches
        if isinstance(m.action, SuggestSkillAction)
    ]

    if not skill_matches:
        return ""

    lines = ["SKILL ACTIVATION SUGGESTION", ""]

    high = [m for m in skill_matches if m.priority == "high"]
    medium = [m for m in skill_matches if m.priority == "medium"]
    low = [m for m in skill_matches if m.priority == "low"]

    if high:
        lines.append("HIGH PRIORITY:")
        for m in high:
            action = m.action
            lines.append(f"  - {action.skill}")
            if action.reason:
                lines.append(f"    Reason: {action.reason}")

    if medium:
        if high:
            lines.append("")
        lines.append("MEDIUM PRIORITY:")
        for m in medium:
            action = m.action
            lines.append(f"  - {action.skill}")
            if action.reason:
                lines.append(f"    Reason: {action.reason}")

    if low:
        if high or medium:
            lines.append("")
        lines.append("LOW PRIORITY:")
        for m in low:
            action = m.action
            lines.append(f"  - {action.skill}")

    lines.append("")
    lines.append("Consider invoking relevant skills with the Skill tool.")

    return "\n".join(lines)


def format_reminder(matches: Sequence[Match]) -> str:
    """Format matches as gentle reminder (stdout for Stop hook)."""
    skill_matches = [
        m for m in matches
        if isinstance(m.action, SuggestSkillAction)
    ]

    if not skill_matches:
        return ""

    lines = ["Skill Reminder", ""]

    high = [m for m in skill_matches if m.priority == "high"]

    if high:
        lines.append("Consider:")
        for m in high:
            action = m.action
            reason = action.reason or f"Use {action.skill}"
            lines.append(f"  - {action.skill}: {reason}")
    else:
        top = skill_matches[:2]
        lines.append("Consider:")
        for m in top:
            action = m.action
            lines.append(f"  - {action.skill}")

    return "\n".join(lines)


def format_user_prompt_output(matches: Sequence[Match]) -> dict:
    """Format output for UserPromptSubmit hook."""
    if not matches:
        return {}

    context_parts: list[str] = []

    skill_text = format_skill_suggestions(matches)
    if skill_text:
        context_parts.append(skill_text)

    for m in matches:
        if isinstance(m.action, InjectContextAction):
            context_parts.append(m.action.context)

    if not context_parts:
        return {}

    return {
        "hookSpecificOutput": {
            "hookEventName": "UserPromptSubmit",
            "additionalContext": "\n\n".join(context_parts),
        }
    }


def format_stop_output(matches: Sequence[Match]) -> str:
    """Format output for Stop hook (stdout reminder)."""
    return format_reminder(matches)


def format_subagent_stop_output(matches: Sequence[Match]) -> dict | None:
    """Format output for SubagentStop hook.

    Returns:
        - dict with "decision": "block" for BlockAction
        - dict with hookSpecificOutput for other actions
        - None if no output needed
    """
    for m in matches:
        if isinstance(m.action, BlockAction):
            return {
                "decision": "block",
                "reason": m.action.reason,
            }

    skill_text = format_skill_suggestions(matches)
    if skill_text:
        return {
            "hookSpecificOutput": {
                "hookEventName": "SubagentStop",
                "additionalContext": skill_text,
            }
        }

    return None
