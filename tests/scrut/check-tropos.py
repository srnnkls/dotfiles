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
    overlay = tomllib.loads((root / "phora.local.toml").read_text())
    tropos = root / ".phora-shadow/tropos/source"
    probe = root / ".phora-shadow/home"
    require(
        not (probe / ".phora-shadow").exists(),
        "Generated Phora state must not be deployed into the home",
    )
    provenance = json.loads((tropos.parent / "source.json").read_text())
    declared = tomllib.loads((root / "phora.toml").read_text())["sources"]["tropos"]
    require(
        Path(provenance["repository"]) == Path(declared["path"]).expanduser().resolve()
        and provenance["ref"] == f"refs/heads/{declared['branch']}"
        and (root / declared["build"]["output"]).resolve()
        == (tropos / ".henia/packages/tropos").resolve(),
        "Tropos build must use the source and branch declared in phora.toml",
    )
    canonical = subprocess.check_output(
        ["git", "show", provenance["commit"] + ":skills/code/SKILL.md"],
        cwd=provenance["repository"],
    )
    require(
        (tropos / "skills/code/SKILL.md").read_bytes() == canonical,
        "Tropos source differs from the selected repository commit",
    )
    print("Tropos source: selected repository commit verified")
    for harness, directory in (
        ("claude", ".claude"),
        ("codex", ".codex"),
        ("pi", ".pi/agent"),
    ):
        source = tropos / ".henia/build" / harness
        target = probe / directory
        name = "codex-skills" if harness == "codex" else harness
        binding = overlay["targets"][name]
        require(
            (root / binding["path"]).resolve() == target.resolve()
            and binding.get("imports") == (
                ["tropos"] if harness == "claude"
                else [{"source": "tropos", "branch": harness}]
            )
            and "tropos" not in binding.get("sources", {}),
            f"{harness}: the shared local deployment must explicitly import Tropos and its dependency",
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
        dependency = json.loads((source / "loqui-manifest.json").read_text())
        prefix = "skills/loqui/reference/loqui/"
        require(
            actual == expected | {prefix + p for p in dependency} | local.keys(),
            f"{harness}: deployed inventory differs",
        )
        for relative, original in local.items():
            path = target / relative
            require(
                path.is_symlink() and path.resolve() == original.resolve(),
                f"{path}: local configuration link differs",
            )
        for relative, digest in dependency.items():
            path = target / prefix / relative
            require(
                path.is_file() and not path.is_symlink(),
                f"{path}: transitive dependency must be materialized",
            )
            require(
                hashlib.sha256(path.read_bytes()).hexdigest() == digest,
                f"{path}: transitive dependency bytes differ",
            )
        for relative in sorted(expected):
            path = target / relative
            original = source / relative
            require(
                not path.is_symlink(), f"{path}: compiled package must be materialized"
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
        source = tropos / ".henia/build/claude/skills" / name / "scripts" / name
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
    print("local configuration, helpers and native instruction entrypoints OK")
    print("OMP: uses the Claude deployment; no duplicate tree")


def check_lock(root: Path) -> None:
    tropos = root / ".phora-shadow/tropos/source"
    export = tomllib.loads((tropos / ".henia/build/claude/phora.toml").read_text())
    lock = tomllib.loads((root / "phora.lock").read_text())
    dependencies = [
        source
        for source in lock["sources"]
        if source.get("instance") and source["git"] == export["sources"]["loqui"]["git"]
    ]
    require(
        len(dependencies) == 3
        and len({source["instance"] for source in dependencies}) == 3,
        "expected three transitive Loqui instances in the Phora lock",
    )
    require(
        {source["commit"] for source in dependencies}
        == {export["sources"]["loqui"]["rev"]},
        "transitive Loqui pin differs from Tropos export",
    )
    print("transitive Loqui: three distinct instances pinned to Tropos export")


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
