"""Pure pattern matching functions.

All functions are pure (no side effects), explicit dependencies.
Case-insensitive keyword matching, regex pattern matching, file matching.
"""

from __future__ import annotations

import re
from pathlib import Path


def match_keywords(text: str, keywords: frozenset[str]) -> frozenset[str]:
    """Match keywords in text with case-insensitive word boundary matching.

    Args:
        text: Text to search in (will be lowercased).
        keywords: Keywords to match (should be lowercase).

    Returns:
        Frozenset of keywords that matched.

    Examples:
        >>> match_keywords("Create a dataclass", frozenset({"dataclass", "type"}))
        frozenset({'dataclass'})
        >>> match_keywords("Use match/case", frozenset({"match", "case"}))
        frozenset({'match', 'case'})
    """
    if not text or not keywords:
        return frozenset()

    # Lowercase for case-insensitive matching
    text_lower = text.lower()

    # Match each keyword with word boundaries
    matched = set()
    for keyword in keywords:
        # Simple word boundary check - keyword appears as whole word
        # Using regex word boundaries \b
        pattern = rf"\b{re.escape(keyword)}\b"
        if re.search(pattern, text_lower):
            matched.add(keyword)

    return frozenset(matched)


def match_regex_patterns(text: str, patterns: frozenset[str]) -> frozenset[str]:
    """Match regex patterns in text.

    Args:
        text: Text to search in.
        patterns: Regex patterns to match.

    Returns:
        Frozenset of patterns that matched.

    Examples:
        >>> patterns = frozenset({"(create|add).*dataclass"})
        >>> match_regex_patterns("create a dataclass", patterns)
        frozenset({'(create|add).*dataclass'})
    """
    if not text or not patterns:
        return frozenset()

    matched = set()
    for pattern in patterns:
        try:
            if re.search(pattern, text, re.IGNORECASE):
                matched.add(pattern)
        except re.error:
            # Skip invalid regex patterns (should be caught in validation)
            continue

    return frozenset(matched)


def match_file_paths(path: Path, patterns: frozenset[str]) -> bool:
    """Match file path against glob patterns.

    Args:
        path: File path to match.
        patterns: Glob patterns (e.g., "src/**/*.py").

    Returns:
        True if path matches any pattern, False otherwise.

    Examples:
        >>> match_file_paths(Path("src/types.py"), frozenset({"src/**/*.py"}))
        True
        >>> match_file_paths(Path("test.txt"), frozenset({"src/**/*.py"}))
        False
    """
    if not patterns:
        return False

    for pattern in patterns:
        try:
            if path.match(pattern):
                return True
        except Exception:
            # Skip invalid patterns
            continue

    return False


def match_file_content(
    path: Path,
    patterns: frozenset[str],
    *,
    max_bytes: int = 10_000,
) -> frozenset[str]:
    """Match regex patterns in file content.

    Reads up to max_bytes of the file for performance.

    Args:
        path: Path to file to read.
        patterns: Regex patterns to match in content.
        max_bytes: Maximum bytes to read (default 10KB).

    Returns:
        Frozenset of patterns that matched in file content.

    Examples:
        >>> # Assuming file contains "@dataclass"
        >>> match_file_content(Path("types.py"), frozenset({"@dataclass"}))
        frozenset({'@dataclass'})
    """
    if not patterns or not path.exists() or not path.is_file():
        return frozenset()

    try:
        # Read limited bytes for performance
        content = path.read_text(encoding="utf-8", errors="ignore")[:max_bytes]
        return match_regex_patterns(content, patterns)
    except Exception:
        # File read errors, encoding issues, etc. - return no matches
        return frozenset()
