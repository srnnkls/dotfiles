#!/usr/bin/env python3
"""Assert the complete Tropos build and local dotfiles share one Phora home."""

from __future__ import annotations

import os
import hashlib
import json
from pathlib import Path
import sys
import subprocess
import tomllib


def require(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(message)


def check(root: Path) -> None:
    overlay = tomllib.loads((root / ".phora/deploy/phora.local.toml").read_text())
    tropos = root / ".phora-shadow/tropos/source"
    probe = root / ".phora-shadow/home"
    require(
        not (probe / ".phora-shadow").exists(),
        "Generated Phora state must not be deployed into the home",
    )
    for harness, directory in (
        ("claude", ".claude"),
        ("codex", ".codex"),
        ("pi", ".pi/agent"),
    ):
        source = tropos.parent / "build" / harness
        target = probe / directory
        name = "codex-skills" if harness == "codex" else harness
        binding = overlay["targets"][name]
        require(
            (root / ".phora/deploy" / binding["path"]).resolve() == target.resolve()
            and f"tropos-{harness}" in binding["sources"],
            f"{harness}: deployment must select the native Henia output",
        )
        expected = {
            str(p.relative_to(source))
            for p in source.rglob("*")
            if p.is_file() and ".git" not in p.parts and p.name != "phora.toml"
        }
        local = {}
        if harness == "claude":
            local = {
                str(p.relative_to(root / ".claude")): p
                for p in (root / ".claude").rglob("*")
                if p.is_file()
            }
        elif harness == "pi":
            paths = [
                *(root / ".pi/extensions").rglob("*"),
                root / ".pi/settings/pi-vertex.json",
                root / ".pi/fnox.toml",
            ]
            local = {str(p.relative_to(root / ".pi")): p for p in paths if p.is_file()}
        actual = {str(p.relative_to(target)) for p in target.rglob("*") if p.is_file()}
        require(actual == expected | local.keys(), f"{harness}: deployed inventory differs")
        for relative, original in local.items():
            path = target / relative
            require(
                path.is_symlink() and path.resolve() == original.resolve(),
                f"{path}: local configuration link differs",
            )
        for relative in sorted(expected):
            path = target / relative
            original = source / relative
            require(
                path.is_symlink() and path.resolve() == original.resolve(), f"{path}: expected native output link"
            )
            require(path.read_bytes() == original.read_bytes(), f"{path}: bytes differ")
            require(
                (path.stat().st_mode & 0o777) == (original.stat().st_mode & 0o777),
                f"{path}: mode differs",
            )
        skills = {p.parent.name for p in (source / "skills").glob("*/SKILL.md")}
        require(
            len(skills) == 25
            and all(
                (target / "skills" / name / "SKILL.md").is_file() for name in skills
            ),
            f"{harness}: expected all 25 Tropos skills",
        )
        print(f"{harness}: 25 skills and transitive Loqui deployed in shared home")
    for name in ("peer", "issue"):
        target = probe / ".local/bin" / name
        source = tropos.parent / "build/claude/skills" / name / "scripts" / name
        require(
            target.is_symlink() and target.resolve() == source.resolve(),
            f"{name}: helper link differs",
        )
        require(os.access(target, os.X_OK), f"{name}: helper is not executable")
    require(
        (probe / ".config/codex/config.toml").resolve()
        == (root / ".config/codex/config.toml").resolve(),
        "Codex configuration must retain its identity path",
    )
    require(not (probe / ".omp").exists(), "OMP must use the shared Claude deployment")
    guides = tropos / "skills/loqui/reference/loqui"
    for language in ("bash", "elisp", "go", "python", "rust", "zig"):
        for directory in (".claude", ".codex", ".pi/agent"):
            relative = f"languages/{language}/README.md"
            require((probe / directory / "skills/loqui/reference/loqui" / relative).read_bytes() == (guides / relative).read_bytes(), f"{directory}: missing or changed {language} guide")
    print("local configuration, helpers and native instruction entrypoints OK")
    print("OMP: uses the Claude deployment; no duplicate tree")


def check_lock(root: Path) -> None:
    tropos = root / ".phora-shadow/tropos/source"
    export = tomllib.loads((tropos / "phora.toml").read_text())
    lock = tomllib.loads((root / "phora.lock").read_text())
    declared = tomllib.loads((root / "phora.toml").read_text())["sources"]["tropos"]
    selected = next(entry for entry in lock["sources"] if entry["name"] == "tropos" and not entry.get("instance"))
    require(declared.get("transitive") is True and "build" not in declared, "Tropos must use native imports and hooks")
    require(selected["git"] == str(Path(declared["path"]).expanduser().resolve()) and selected["resolved"] == declared["branch"], "Tropos must use the declared repository and branch")
    canonical = subprocess.check_output(["git", "show", selected["commit"] + ":skills/code/SKILL.md"], cwd=Path(declared["path"]).expanduser())
    require((tropos / "skills/code/SKILL.md").read_bytes() == canonical, "Tropos source differs from its pinned repository commit")
    print("Tropos source: selected repository commit verified")
    dependencies = [entry for entry in lock["sources"] if entry.get("instance") and entry["git"] == export["sources"]["loqui"]["git"]]
    require(len(dependencies) == 1 and bool(dependencies[0]["commit"]), "Loqui must be pinned once as a transitive Tropos dependency")
    guides = tropos / "skills/loqui/reference/loqui"
    expected = {str(p.relative_to(guides)): hashlib.sha256(p.read_bytes()).hexdigest() for p in guides.rglob("*") if p.is_file()}
    require(bool(expected), "Loqui staging is empty")
    for directory in (".claude", ".codex", ".pi/agent"):
        deployed = root / ".phora-shadow/home" / directory / "skills/loqui/reference/loqui"
        actual = {str(p.relative_to(deployed)): hashlib.sha256(p.read_bytes()).hexdigest() for p in deployed.rglob("*") if p.is_file()}
        require(actual == expected, f"{directory}: transitive Loqui inventory or bytes differ")
    print("transitive Loqui: one pinned input shared by all three deployments")


if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve()
    if "--lock" in sys.argv[2:]:
        check_lock(root)
    elif "--snapshot" in sys.argv[2:]:
        base = root / ".phora-shadow/home"
        print(
            json.dumps(
                {
                    str(p.relative_to(base)): [
                        hashlib.sha256(p.read_bytes()).hexdigest(),
                        p.stat().st_mode & 0o777,
                        os.readlink(p) if p.is_symlink() else None,
                    ]
                    for p in sorted(base.rglob("*"))
                    if p.is_file()
                },
                sort_keys=True,
            )
        )
    else:
        check(root)
