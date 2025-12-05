"""Analysis pipeline for prompt and file analysis.

Pure functions that compose matchers to analyze prompts and files,
returning SkillMatch objects sorted by priority.
"""

from __future__ import annotations

from pathlib import Path
from typing import Sequence

from skill_activation.matchers import (
    match_file_content,
    match_file_paths,
    match_keywords,
    match_regex_patterns,
)
from skill_activation.types import SkillMatch, SkillRuleSet


def analyze_prompt(prompt: str, rules: SkillRuleSet) -> list[SkillMatch]:
    """Analyze user prompt and return matching skills.

    Pure function: delegates to matchers, composes results into SkillMatch objects.

    Args:
        prompt: User prompt text to analyze.
        rules: Skill rules to match against.

    Returns:
        List of SkillMatch objects, sorted by priority (high→medium→low).

    Examples:
        >>> rules = load_skill_rules()
        >>> matches = analyze_prompt("create a dataclass", rules)
        >>> matches[0].skill_name
        'python-domain-types'
    """
    if not prompt or not rules:
        return []

    matches: list[SkillMatch] = []

    for skill_name, rule in rules.items():
        # Match keywords
        matched_keywords = match_keywords(
            prompt,
            rule.prompt_triggers.keywords,
        )

        # Match intent patterns
        matched_patterns = match_regex_patterns(
            prompt,
            rule.prompt_triggers.intent_patterns,
        )

        # If any matches, create SkillMatch
        if matched_keywords or matched_patterns:
            all_matched = matched_keywords | matched_patterns

            # Build human-readable reason
            reason_parts = []
            if matched_keywords:
                kw_list = ", ".join(sorted(matched_keywords)[:3])
                reason_parts.append(f"keywords: {kw_list}")
            if matched_patterns:
                pattern_count = len(matched_patterns)
                reason_parts.append(f"{pattern_count} intent pattern(s)")

            reason = f"Matched {' and '.join(reason_parts)}"

            matches.append(
                SkillMatch(
                    skill_name=skill_name,
                    priority=rule.priority,
                    reason=reason,
                    matched_patterns=all_matched,
                )
            )

    # Sort by priority: high → medium → low
    return _sort_by_priority(matches)


def analyze_files(
    files: Sequence[Path],
    rules: SkillRuleSet,
) -> list[SkillMatch]:
    """Analyze edited files and return matching skills.

    Pure function: delegates to matchers, composes results into SkillMatch objects.

    Args:
        files: File paths to analyze.
        rules: Skill rules to match against.

    Returns:
        List of SkillMatch objects, sorted by priority (high→medium→low).

    Examples:
        >>> rules = load_skill_rules()
        >>> matches = analyze_files([Path("src/types.py")], rules)
        >>> any(m.skill_name == "python-domain-types" for m in matches)
        True
    """
    if not files or not rules:
        return []

    matches: list[SkillMatch] = []

    for skill_name, rule in rules.items():
        matched_files: set[Path] = set()
        matched_patterns: set[str] = set()

        for file_path in files:
            # Match file path patterns
            if match_file_paths(file_path, rule.file_triggers.path_patterns):
                matched_files.add(file_path)
                matched_patterns.add(f"path:{file_path.name}")

            # Match file content patterns
            content_matches = match_file_content(
                file_path,
                rule.file_triggers.content_patterns,
            )
            if content_matches:
                matched_files.add(file_path)
                matched_patterns.update(content_matches)

        # If any files matched, create SkillMatch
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

    # Sort by priority: high → medium → low
    return _sort_by_priority(matches)


def _sort_by_priority(matches: list[SkillMatch]) -> list[SkillMatch]:
    """Sort matches by priority: high → medium → low.

    Args:
        matches: List of SkillMatch objects to sort.

    Returns:
        Sorted list (high priority first).
    """
    priority_order = {"high": 0, "medium": 1, "low": 2}
    return sorted(matches, key=lambda m: priority_order[m.priority])
