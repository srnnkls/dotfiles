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


def deployment(root: Path) -> tuple[dict, dict[str, Path]]:
    overlay = tomllib.loads((root / "phora.local.toml").read_text())
    paths = {
        name: (root / Path(target["path"]).expanduser()).resolve()
        for name, target in overlay["targets"].items()
    }
    return overlay["targets"], paths


def harnesses(targets: dict) -> list[tuple[str, str]]:
    return [
        (harness, name)
        for harness, name in (("claude", "claude"), ("codex", "codex-skills"), ("pi", "pi"))
        if name in targets and f"tropos-{harness}" in targets[name].get("sources", {})
    ]


def check(root: Path) -> None:
    targets, paths = deployment(root)
    tropos = paths["tropos"]
    for harness, name in harnesses(targets):
        source = root / ".henia" / harness
        target = paths[name]
        expected = {
            str(p.relative_to(source))
            for p in source.rglob("*")
            if p.is_file() and ".git" not in p.parts and p.name != "phora.toml"
        }
        local = {}
        if harness == "claude" and "claude" in targets[name].get("sources", {}):
            local = {
                str(p.relative_to(root / ".claude")): p
                for p in (root / ".claude").rglob("*")
                if p.is_file()
            }
        elif harness == "pi" and "pi" in targets[name].get("sources", {}):
            local_paths = [
                *(root / ".pi/extensions").rglob("*"),
                root / ".pi/settings/pi-vertex.json",
                root / ".pi/fnox.toml",
            ]
            local = {str(p.relative_to(root / ".pi")): p for p in local_paths if p.is_file()}
        actual = {str(p.relative_to(target)) for p in target.rglob("*") if p.is_file()}
        require(expected | local.keys() <= actual, f"{harness}: deployed inventory is incomplete")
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
        print(f"{harness}: 25 skills and transitive Loqui deployed")
    for name in ("peer", "issue"):
        if "bin" not in targets or name not in targets["bin"].get("sources", {}):
            continue
        target = paths["bin"] / name
        source = root / ".henia/claude/skills" / name / "scripts" / name
        require(
            target.is_symlink() and target.resolve() == source.resolve(),
            f"{name}: helper link differs",
        )
        require(os.access(target, os.X_OK), f"{name}: helper is not executable")
    if "codex" in targets:
        require(
            (paths["codex"] / "config.toml").resolve()
            == (root / ".config/codex/config.toml").resolve(),
            "Codex configuration must retain its identity path",
        )
    require("omp" not in targets, "OMP must use the shared Claude deployment")
    guides = tropos / "skills/loqui/reference/loqui"
    for language in ("bash", "elisp", "go", "python", "rust", "zig"):
        for harness, name in harnesses(targets):
            relative = f"languages/{language}/README.md"
            require((paths[name] / "skills/loqui/reference/loqui" / relative).read_bytes() == (guides / relative).read_bytes(), f"{harness}: missing or changed {language} guide")
    print("local configuration, helpers and native instruction entrypoints OK")
    print("OMP: uses the Claude deployment; no duplicate tree")


def check_lock(root: Path) -> None:
    targets, paths = deployment(root)
    tropos = paths["tropos"]
    export = tomllib.loads((tropos / "phora.toml").read_text())
    lock = tomllib.loads((root / "phora.lock").read_text())
    declared = tomllib.loads((root / "phora.toml").read_text())["sources"]["tropos"]
    selected = next(entry for entry in lock["sources"] if entry["name"] == "tropos" and not entry.get("instance"))
    require(declared.get("transitive") is True and "build" not in declared, "Tropos must use native imports and hooks")
    require(selected["git"] == str(Path(declared["path"]).expanduser().resolve()) and selected["resolved"] == declared["branch"], "Tropos must use the declared repository and branch")
    repository = Path(declared["path"]).expanduser()
    command = ["git", "rev-parse", "--path-format=absolute", "--git-common-dir"]
    require(
        subprocess.check_output(command, cwd=tropos) == subprocess.check_output(command, cwd=repository),
        "Tropos build input must be a worktree of the declared repository",
    )
    branch = subprocess.check_output(["git", "branch", "--show-current"], cwd=tropos, text=True).strip()
    require(branch == declared["branch"], "Tropos build input must use the selected branch")
    require(not (root / "resources/tropos").exists(), "Tropos must be built directly from its checkout")
    print("Tropos source: selected local worktree verified")
    dependencies = [entry for entry in lock["sources"] if entry.get("instance") and entry["git"] == export["sources"]["loqui"]["git"]]
    require(len(dependencies) == 1 and bool(dependencies[0]["commit"]), "Loqui must be pinned once as a transitive Tropos dependency")
    guides = tropos / "skills/loqui/reference/loqui"
    expected = {str(p.relative_to(guides)): hashlib.sha256(p.read_bytes()).hexdigest() for p in guides.rglob("*") if p.is_file()}
    require(bool(expected), "Loqui dependency is empty")
    for harness, name in harnesses(targets):
        deployed = paths[name] / "skills/loqui/reference/loqui"
        actual = {str(p.relative_to(deployed)): hashlib.sha256(p.read_bytes()).hexdigest() for p in deployed.rglob("*") if p.is_file()}
        require(expected.items() <= actual.items(), f"{harness}: transitive Loqui inventory or bytes differ")
    print("transitive Loqui: one pinned input shared by selected deployments")


if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve()
    if "--lock" in sys.argv[2:]:
        check_lock(root)
    elif "--snapshot" in sys.argv[2:]:
        targets, paths = deployment(root)
        print(
            json.dumps(
                {
                    f"{name}/{p.relative_to(base)}": [
                        hashlib.sha256(p.read_bytes()).hexdigest(),
                        p.stat().st_mode & 0o777,
                        os.readlink(p) if p.is_symlink() else None,
                    ]
                    for name, base in paths.items()
                    if targets[name].get("phase") != "prepare"
                    for p in sorted(base.rglob("*"))
                    if p.is_file()
                },
                sort_keys=True,
            )
        )
    else:
        check(root)
