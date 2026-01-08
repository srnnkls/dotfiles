#!/usr/bin/env -S uv run
# /// script
# requires-python = ">=3.13"
# ///
"""Parse dotter configuration to extract managed paths.

Reads global.toml for file mappings and local.toml for enabled packages.
Outputs JSON with resolved target paths for policy evaluation.
"""
from __future__ import annotations

import json
import os
import sys
import tomllib
from pathlib import Path


def expand_path(path: str) -> str:
    """Expand ~ and environment variables in path."""
    return os.path.expanduser(os.path.expandvars(path))


def parse_target(value: str | dict) -> str | None:
    """Extract target path from dotter file mapping value."""
    if isinstance(value, str):
        return value
    if isinstance(value, dict) and "target" in value:
        return value["target"]
    return None


def parse_global_config(path: Path) -> dict[str, list[str]]:
    """Parse global.toml and return package -> target paths mapping."""
    if not path.exists():
        return {}

    with path.open("rb") as f:
        config = tomllib.load(f)

    packages: dict[str, list[str]] = {}
    for section, content in config.items():
        if not isinstance(content, dict):
            continue
        files = content.get("files", {})
        if not isinstance(files, dict):
            continue

        targets: list[str] = []
        for value in files.values():
            target = parse_target(value)
            if target:
                targets.append(expand_path(target))
        if targets:
            packages[section] = targets

    return packages


def parse_local_config(path: Path) -> list[str]:
    """Parse local.toml and return list of enabled packages."""
    if not path.exists():
        return []

    with path.open("rb") as f:
        config = tomllib.load(f)

    packages = config.get("packages", [])
    return packages if isinstance(packages, list) else []


def get_managed_paths(dotter_dir: Path) -> list[str]:
    """Get all target paths from enabled packages."""
    global_config = parse_global_config(dotter_dir / "global.toml")
    enabled_packages = parse_local_config(dotter_dir / "local.toml")

    managed: list[str] = []
    for package in enabled_packages:
        if package in global_config:
            managed.extend(global_config[package])

    return sorted(set(managed))


def main() -> None:
    try:
        dotter_dir = Path.home() / "dotfiles" / ".dotter"
        managed_paths = get_managed_paths(dotter_dir)
        result = {"managed_paths": managed_paths}
        print(json.dumps(result))
    except Exception as e:
        print(json.dumps({"error": str(e), "managed_paths": []}))


if __name__ == "__main__":
    main()
