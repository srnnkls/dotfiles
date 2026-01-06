#!/usr/bin/env -S uv run
# /// script
# requires-python = ">=3.13"
# ///
"""Parse shell commands for policy evaluation.

Tokenizes, splits compound commands, expands paths, and parses flags.
"""
from __future__ import annotations

import json
import os
import re
import shlex
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

COMPOUND_OPERATORS = ("&&", "||", ";", "|")

FLAG_SPECS: dict[str, dict[str, str]] = {
    "rm": {"r": "recursive", "R": "recursive", "f": "force", "i": "interactive"},
    "chmod": {"R": "recursive"},
    "chown": {"R": "recursive"},
    "cp": {"r": "recursive", "R": "recursive", "f": "force"},
    "mv": {"f": "force", "i": "interactive"},
    "ln": {"s": "symbolic", "f": "force"},
}


@dataclass(frozen=True, kw_only=True)
class ParsedCommand:
    program: str
    args: tuple[str, ...]
    resolved_paths: tuple[str, ...]
    flags: dict[str, bool] = field(default_factory=dict)

    def to_dict(self) -> dict[str, Any]:
        return {
            "program": self.program,
            "args": list(self.args),
            "resolved_paths": list(self.resolved_paths),
            "flags": self.flags,
        }


@dataclass(frozen=True, kw_only=True)
class CommandAnalysis:
    commands: tuple[ParsedCommand, ...]
    is_compound: bool
    operators: tuple[str, ...]
    parse_error: str | None = None

    def to_dict(self) -> dict[str, Any]:
        return {
            "commands": [cmd.to_dict() for cmd in self.commands],
            "is_compound": self.is_compound,
            "operators": list(self.operators),
            "parse_error": self.parse_error,
        }


def split_compound(raw: str) -> list[tuple[str, str | None]]:
    """Split command on compound operators, returning (cmd, operator) pairs.

    The last command has None as its operator.
    """
    pattern = r"(\s*(?:&&|\|\||[;|])\s*)"
    parts = re.split(pattern, raw)

    result: list[tuple[str, str | None]] = []
    current_cmd = ""

    for part in parts:
        stripped = part.strip()
        if stripped in COMPOUND_OPERATORS:
            if current_cmd.strip():
                result.append((current_cmd.strip(), stripped))
            current_cmd = ""
        else:
            current_cmd += part

    if current_cmd.strip():
        result.append((current_cmd.strip(), None))

    return result if result else [(raw, None)]


def tokenize(cmd: str) -> list[str]:
    """Tokenize command with shlex, returning empty list on parse error."""
    try:
        return shlex.split(cmd)
    except ValueError:
        return []


def expand_path(token: str) -> str:
    """Expand ~ and environment variables in a path token."""
    return os.path.expanduser(os.path.expandvars(token))


def is_path_like(token: str) -> bool:
    """Check if token looks like a path (contains / or starts with ~ or .)."""
    if token.startswith("-"):
        return False
    return (
        "/" in token
        or token.startswith("~")
        or token.startswith(".")
        or token.startswith("$HOME")
        or token.startswith("$PWD")
    )


def parse_flags(program: str, args: list[str]) -> dict[str, bool]:
    """Parse flags semantically for known programs."""
    spec = FLAG_SPECS.get(program, {})
    if not spec:
        return {}

    flags: dict[str, bool] = {name: False for name in set(spec.values())}

    for arg in args:
        if not arg.startswith("-"):
            continue

        if arg.startswith("--"):
            long_flag = arg[2:].split("=")[0]
            if long_flag in flags:
                flags[long_flag] = True
        else:
            for char in arg[1:]:
                if char in spec:
                    flags[spec[char]] = True

    return flags


def parse_single_command(cmd: str) -> ParsedCommand:
    """Parse a single (non-compound) command."""
    tokens = tokenize(cmd)

    if not tokens:
        return ParsedCommand(
            program="",
            args=(),
            resolved_paths=(),
            flags={},
        )

    program = Path(tokens[0]).name
    args = tuple(tokens[1:])

    path_tokens = [t for t in tokens[1:] if is_path_like(t)]
    resolved_paths = tuple(expand_path(p) for p in path_tokens)

    flags = parse_flags(program, list(args))

    return ParsedCommand(
        program=program,
        args=args,
        resolved_paths=resolved_paths,
        flags=flags,
    )


def analyze_command(raw: str) -> CommandAnalysis:
    """Analyze a shell command, handling compound commands."""
    if not raw.strip():
        return CommandAnalysis(
            commands=(),
            is_compound=False,
            operators=(),
            parse_error="empty command",
        )

    try:
        parts = split_compound(raw)
        commands = tuple(parse_single_command(cmd) for cmd, _ in parts)
        operators = tuple(op for _, op in parts if op is not None)

        return CommandAnalysis(
            commands=commands,
            is_compound=len(commands) > 1,
            operators=operators,
        )
    except Exception as e:
        return CommandAnalysis(
            commands=(),
            is_compound=False,
            operators=(),
            parse_error=str(e),
        )


def main() -> None:
    try:
        raw = sys.stdin.read()
        event = json.loads(raw)
        command = event.get("tool_input", {}).get("command", "")

        if not command:
            result = {"error": "no command in tool_input"}
        else:
            analysis = analyze_command(command)
            result = analysis.to_dict()

        print(json.dumps(result))
    except json.JSONDecodeError as e:
        print(json.dumps({"error": f"invalid JSON: {e}"}))
    except Exception as e:
        print(json.dumps({"error": str(e)}))


if __name__ == "__main__":
    main()
