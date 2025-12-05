"""Output formatting functions.

Pure functions that format SkillMatch objects into human-readable strings
for prompt injection and post-completion reminders.
"""

from __future__ import annotations

from typing import Sequence

from skill_activation.types import SkillMatch


def format_injection(matches: Sequence[SkillMatch]) -> str:
    """Format skill matches for prompt injection.

    Creates a prominent reminder to consider relevant skills.
    High-priority skills listed first.

    Args:
        matches: SkillMatch objects to format (should be sorted by priority).

    Returns:
        Formatted string to inject into prompt, or empty string if no matches.

    Examples:
        >>> matches = [SkillMatch(skill_name="python-domain-types", priority="high", ...)]
        >>> formatted = format_injection(matches)
        >>> "python-domain-types" in formatted
        True
    """
    if not matches:
        return ""

    lines = ["🎯 SKILL ACTIVATION SUGGESTION"]
    lines.append("")

    # Group by priority
    high_priority = [m for m in matches if m.priority == "high"]
    medium_priority = [m for m in matches if m.priority == "medium"]
    low_priority = [m for m in matches if m.priority == "low"]

    # Format high priority (most important)
    if high_priority:
        lines.append("HIGH PRIORITY:")
        for match in high_priority:
            lines.append(f"  • {match.skill_name}")
            lines.append(f"    Reason: {match.reason}")

    # Format medium priority
    if medium_priority:
        if high_priority:
            lines.append("")
        lines.append("MEDIUM PRIORITY:")
        for match in medium_priority:
            lines.append(f"  • {match.skill_name}")
            lines.append(f"    Reason: {match.reason}")

    # Format low priority
    if low_priority:
        if high_priority or medium_priority:
            lines.append("")
        lines.append("LOW PRIORITY:")
        for match in low_priority:
            lines.append(f"  • {match.skill_name}")

    lines.append("")
    lines.append("Consider invoking relevant skills with the Skill tool.")
    lines.append("=" * 60)
    lines.append("")

    return "\n".join(lines)


def format_reminder(matches: Sequence[SkillMatch]) -> str:
    """Format skill matches for post-completion reminder.

    Creates a gentle, non-blocking reminder about relevant skills.
    More concise than injection format.

    Args:
        matches: SkillMatch objects to format (should be sorted by priority).

    Returns:
        Formatted reminder string, or empty string if no matches.

    Examples:
        >>> matches = [SkillMatch(skill_name="python-composition", priority="high", ...)]
        >>> formatted = format_reminder(matches)
        >>> "python-composition" in formatted
        True
    """
    if not matches:
        return ""

    lines = ["💡 Skill Reminder"]
    lines.append("")

    # Only show high priority in reminders (keep it gentle)
    high_priority = [m for m in matches if m.priority == "high"]

    if high_priority:
        lines.append("Consider reviewing these principles:")
        for match in high_priority:
            lines.append(f"  • {match.skill_name}: {match.reason}")
    else:
        # Show top 2 if no high priority
        top_matches = matches[:2]
        lines.append("Consider reviewing:")
        for match in top_matches:
            lines.append(f"  • {match.skill_name}")

    return "\n".join(lines)
