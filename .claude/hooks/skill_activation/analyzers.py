"""Analysis pipeline for hook context analysis.

Pure functions that compose matchers to analyze hook contexts,
returning SkillMatch objects sorted by priority.
"""

from __future__ import annotations

from pathlib import Path
from typing import Sequence

from skill_activation.matchers import (
    match_file_content,
    match_file_paths,
    match_trigger,
)
from skill_activation.types import HookContext, HookEvent, SkillMatch, SkillRuleSet


def analyze_hook(
    hook_event: HookEvent,
    context: HookContext,
    rules: SkillRuleSet,
) -> list[SkillMatch]:
    """Analyze hook context and return matching skills.

    Main entry point for all hook-based skill activation.
    Looks up triggers for the specified hook event in each rule
    and matches them against the provided context.

    Args:
        hook_event: The hook event type (e.g., "UserPromptSubmit", "SubagentStop").
        context: Hook context dict with field values.
        rules: Skill rules to match against.

    Returns:
        List of SkillMatch objects, sorted by priority (high→medium→low).

    Examples:
        >>> rules = load_skill_rules()
        >>> context = {"prompt": "create a dataclass"}
        >>> matches = analyze_hook("UserPromptSubmit", context, rules)
        >>> matches[0].skill_name
        'python-domain-types'
    """
    if not context or not rules:
        return []

    matches: list[SkillMatch] = []

    for skill_name, rule in rules.items():
        trigger = rule.triggers.get(hook_event)
        if not trigger:
            continue

        matched = match_trigger(trigger, context)
        if matched:
            reason = _format_match_reason(matched)
            matches.append(
                SkillMatch(
                    skill_name=skill_name,
                    priority=rule.priority,
                    reason=reason,
                    matched_patterns=matched,
                )
            )

    return _sort_by_priority(matches)


def _format_match_reason(matched: frozenset[str]) -> str:
    """Format matched patterns into human-readable reason.

    Args:
        matched: Set of matched patterns.

    Returns:
        Human-readable reason string.
    """
    if len(matched) <= 3:
        pattern_list = ", ".join(sorted(matched))
        return f"Matched {pattern_list}"

    pattern_list = ", ".join(sorted(matched)[:3])
    return f"Matched {pattern_list} (+{len(matched) - 3} more)"


def analyze_prompt(prompt: str, rules: SkillRuleSet) -> list[SkillMatch]:
    """Analyze user prompt and return matching skills.

    Convenience wrapper around analyze_hook for UserPromptSubmit.

    Args:
        prompt: User prompt text to analyze.
        rules: Skill rules to match against.

    Returns:
        List of SkillMatch objects, sorted by priority (high→medium→low).
    """
    if not prompt:
        return []

    context: HookContext = {
        "prompt": prompt,
        "keywords": prompt,
        "intent_patterns": prompt,
    }

    return analyze_hook("UserPromptSubmit", context, rules)


def analyze_files(
    files: Sequence[Path],
    rules: SkillRuleSet,
) -> list[SkillMatch]:
    """Analyze edited files and return matching skills.

    Legacy function for file-based triggers. Consider using
    analyze_hook with FilesChanged event instead.

    Args:
        files: File paths to analyze.
        rules: Skill rules to match against.

    Returns:
        List of SkillMatch objects, sorted by priority (high→medium→low).
    """
    if not files or not rules:
        return []

    matches: list[SkillMatch] = []

    for skill_name, rule in rules.items():
        # Check for FilesChanged triggers
        file_trigger = rule.triggers.get("FilesChanged")
        if not file_trigger:
            continue

        path_patterns = file_trigger.patterns.get("path_patterns", frozenset())
        content_patterns = file_trigger.patterns.get("content_patterns", frozenset())

        if not path_patterns and not content_patterns:
            continue

        matched_files: set[Path] = set()
        matched_patterns: set[str] = set()

        for file_path in files:
            if match_file_paths(file_path, path_patterns):
                matched_files.add(file_path)
                matched_patterns.add(f"path:{file_path.name}")

            content_matches = match_file_content(file_path, content_patterns)
            if content_matches:
                matched_files.add(file_path)
                matched_patterns.update(content_matches)

        if matched_files:
            file_count = len(matched_files)
            file_names = ", ".join(f.name for f in sorted(matched_files)[:2])
            if file_count > 2:
                file_names += f", +{file_count - 2} more"

            reason = f"Matched in files: {file_names}"

            matches.append(
                SkillMatch(
                    skill_name=skill_name,
                    priority=rule.priority,
                    reason=reason,
                    matched_patterns=frozenset(matched_patterns),
                )
            )

    return _sort_by_priority(matches)


def _sort_by_priority(matches: list[SkillMatch]) -> list[SkillMatch]:
    """Sort matches by priority: high → medium → low."""
    priority_order = {"high": 0, "medium": 1, "low": 2}
    return sorted(matches, key=lambda m: priority_order[m.priority])
