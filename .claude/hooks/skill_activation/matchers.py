"""Pattern matching functions and matcher registry.

Provides matcher functions for different matching strategies
and a registry for looking up matchers by field name.
"""

from __future__ import annotations

import logging
import re
from collections.abc import Callable
from pathlib import Path

from skill_activation.types import HookContext, TriggerSpec

logger = logging.getLogger(__name__)

Matcher = Callable[[str, frozenset[str]], frozenset[str]]


def match_word_boundaries(value: str, patterns: frozenset[str]) -> frozenset[str]:
    """Match patterns as whole words (case-insensitive)."""
    if not value or not patterns:
        return frozenset()

    value_lower = value.lower()
    matched = set()

    for keyword in patterns:
        pattern = rf"\b{re.escape(keyword.lower())}\b"
        if re.search(pattern, value_lower):
            matched.add(keyword)

    return frozenset(matched)


def match_regex(value: str, patterns: frozenset[str]) -> frozenset[str]:
    """Match regex patterns (case-insensitive)."""
    if not value or not patterns:
        return frozenset()

    matched = set()

    for pattern in patterns:
        try:
            if re.search(pattern, value, re.IGNORECASE):
                matched.add(pattern)
        except re.error:
            continue

    return frozenset(matched)


def match_exact(value: str, patterns: frozenset[str]) -> frozenset[str]:
    """Match exact string (case-insensitive)."""
    if not value or not patterns:
        return frozenset()

    value_lower = value.lower()
    return frozenset(p for p in patterns if p.lower() == value_lower)


def match_substring(value: str, patterns: frozenset[str]) -> frozenset[str]:
    """Match substring (case-insensitive)."""
    if not value or not patterns:
        return frozenset()

    value_lower = value.lower()
    return frozenset(p for p in patterns if p.lower() in value_lower)


FIELD_MATCHERS: dict[str, Matcher] = {
    "keywords": match_word_boundaries,
    "intent_patterns": match_regex,
    "prompt": match_word_boundaries,
    "description_patterns": match_regex,
    "agent_types": match_exact,
    "subagent_type": match_exact,
    "tool_names": match_exact,
    "tool_name": match_exact,
    "output_patterns": match_regex,
    "content_patterns": match_regex,
    "path_patterns": match_regex,
}


def match_trigger(trigger: TriggerSpec, context: HookContext) -> frozenset[str]:
    """Match trigger patterns against hook context.

    Uses OR semantics: returns all matched patterns from any field.
    Unknown field names are logged and skipped.
    """
    all_matched: set[str] = set()

    for field_name, patterns in trigger.patterns.items():
        if not patterns:
            continue

        match = FIELD_MATCHERS.get(field_name)
        if match is None:
            logger.warning("Unknown field '%s' in trigger, skipping", field_name)
            continue

        value = context.get(field_name, "")
        if not value:
            continue

        all_matched.update(match(str(value), patterns))

    return frozenset(all_matched)


# Legacy functions for backward compatibility during migration
def match_keywords(text: str, keywords: frozenset[str]) -> frozenset[str]:
    """Match keywords in text with case-insensitive word boundary matching."""
    return KeywordMatcher().match(text, keywords)


def match_regex_patterns(text: str, patterns: frozenset[str]) -> frozenset[str]:
    """Match regex patterns in text."""
    return RegexMatcher().match(text, patterns)


def match_file_paths(path: Path, patterns: frozenset[str]) -> bool:
    """Match file path against glob patterns."""
    if not patterns:
        return False

    for pattern in patterns:
        try:
            if path.match(pattern):
                return True
        except Exception:
            continue

    return False


def match_file_content(
    path: Path,
    patterns: frozenset[str],
    *,
    max_bytes: int = 10_000,
) -> frozenset[str]:
    """Match regex patterns in file content."""
    if not patterns or not path.exists() or not path.is_file():
        return frozenset()

    try:
        content = path.read_text(encoding="utf-8", errors="ignore")[:max_bytes]
        return match_regex_patterns(content, patterns)
    except Exception:
        return frozenset()
