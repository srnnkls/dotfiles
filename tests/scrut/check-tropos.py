#!/usr/bin/env python3
"""Assert that the probe projects the exact complete Tropos build."""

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
    config = root / ".phora/tropos"
    overlay = tomllib.loads((config / "phora.local.toml").read_text())
    tropos = Path(overlay["sources"]["helper-scripts"]["path"])
    probe = root / ".phora-shadow/tropos/home"
    provenance = json.loads((probe.parent / "source.json").read_text())
    require(tropos == probe.parent / "source", "build escaped the local probe tree")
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
        ("codex", ".agents"),
        ("pi", ".pi/agent"),
        ("omp", ".omp/agent"),
    ):
        source = tropos / ".henia/build" / harness
        target = probe / directory
        expected = {
            str(p.relative_to(source))
            for p in source.rglob("*")
            if p.is_file() and ".git" not in p.parts
        }
        actual = {str(p.relative_to(target)) for p in target.rglob("*") if p.is_file()}
        dependency = json.loads((source / "loqui-manifest.json").read_text())
        prefix = "skills/loqui/reference/loqui/"
        require(
            actual == expected | {prefix + p for p in dependency},
            f"{harness}: deployed inventory differs",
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
        count = len(list((target / "skills").glob("*/SKILL.md")))
        require(count == 25, f"{harness}: expected all 25 Tropos skills")
        print(f"{harness}: 25 skills and transitive Loqui deployed in probe home")
    for name in ("peer", "issue"):
        target = probe / ".local/bin" / name
        source = tropos / ".henia/build/claude/skills" / name / "scripts" / name
        require(
            target.is_symlink() and target.resolve() == source.resolve(),
            f"{name}: helper link differs",
        )
        require(os.access(target, os.X_OK), f"{name}: helper is not executable")
    require(
        (probe / ".codex/AGENTS.md").read_text()
        == "Read and apply [Tropos instructions](../.agents/instructions/AGENTS.md).\n",
        "Codex global instruction entrypoint differs",
    )
    print("helpers and native instruction entrypoints OK")


def check_lock(root: Path) -> None:
    config = root / ".phora/tropos"
    overlay = tomllib.loads((config / "phora.local.toml").read_text())
    tropos = Path(overlay["sources"]["helper-scripts"]["path"])
    export = tomllib.loads(
        (tropos / ".henia/packages/dependencies/phora.toml").read_text()
    )
    lock = tomllib.loads((config / "phora.lock").read_text())
    dependencies = [
        source
        for source in lock["sources"]
        if source.get("instance") and source["git"] == export["sources"]["loqui"]["git"]
    ]
    require(
        len(dependencies) == 4
        and len({source["instance"] for source in dependencies}) == 4,
        "expected four transitive Loqui instances in the Phora lock",
    )
    require(
        {source["commit"] for source in dependencies}
        == {export["sources"]["loqui"]["rev"]},
        "transitive Loqui pin differs from Tropos export",
    )
    print("transitive Loqui: four distinct instances pinned to Tropos export")


if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve()
    if "--lock" in sys.argv[2:]:
        check_lock(root)
    elif "--snapshot" in sys.argv[2:]:
        base = root / ".phora-shadow/tropos/home"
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
