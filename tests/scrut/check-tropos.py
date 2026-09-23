#!/usr/bin/env python3
"""Assert Phora deployed the prepared Tropos package and Henia output."""

from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import sys
import tomllib


def require(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(message)


def deployment(root: Path) -> tuple[dict, dict[str, Path]]:
    shared = tomllib.loads((root / "phora.toml").read_text()).get("targets", {})
    local = tomllib.loads((root / "phora.local.toml").read_text()).get("targets", {})
    targets = {name: {**shared.get(name, {}), **local.get(name, {})} for name in shared | local}
    paths = {
        name: (root / Path(target["path"]).expanduser()).resolve()
        for name, target in targets.items()
    }
    return targets, paths


def henia_slices(root: Path, targets: dict) -> dict[str, dict[str, Path]]:
    output = root / ".henia"
    offer = sorted(
        str(p.relative_to(output)) for p in output.rglob("*") if p.is_file() and ".git" not in p.parts
    )
    slices = {}
    for name, target in targets.items():
        binding = target.get("sources", {})
        if not isinstance(binding, dict) or "henia" not in binding:
            continue
        mapped = {}
        for entry in binding["henia"]["take"]:
            require(isinstance(entry, dict) and len(entry) == 1, f"{name}: henia takes renames only")
            [(source, destination)] = entry.items()
            if source.endswith("/"):
                prefix = "" if destination == "." else destination.rstrip("/") + "/"
                leaves = [leaf for leaf in offer if leaf.startswith(source)]
                require(bool(leaves), f"{name}: {source} is not in the Henia output")
                mapped |= {prefix + leaf.removeprefix(source): output / leaf for leaf in leaves}
            else:
                require(source in offer, f"{name}: {source} is not in the Henia output")
                mapped[destination] = output / source
        slices[name] = mapped
    return slices


def linked(path: Path, original: Path) -> None:
    require(path.is_symlink() and path.resolve() == original.resolve(), f"{path}: expected a link to {original}")
    require(path.read_bytes() == original.read_bytes(), f"{path}: bytes differ")
    require((path.stat().st_mode & 0o777) == (original.stat().st_mode & 0o777), f"{path}: mode differs")


def check(root: Path) -> None:
    targets, paths = deployment(root)
    slices = henia_slices(root, targets)
    require({"claude", "codex", "pi"} <= slices.keys(), "Claude, Codex and Pi must deploy Henia output")
    for name, mapped in sorted(slices.items()):
        for relative, original in mapped.items():
            linked(paths[name] / relative, original)
        print(f"{name}: Henia slice linked")
    for tool in ("peer", "issue"):
        require(os.access(paths["bin"] / tool, os.X_OK), f"{tool}: helper is not executable")
    rules = root / ".tropos/rules/fas"
    leaves = [p for p in rules.rglob("*") if p.is_file()]
    require(bool(leaves), "FAS rules are missing from the prepared package")
    for original in leaves:
        linked(paths["fas"] / "rules" / original.relative_to(rules), original)
    print("fas: rules linked from the prepared package")
    for relative in (p.relative_to(root / ".claude") for p in (root / ".claude").rglob("*") if p.is_file()):
        linked(paths["claude"] / relative, root / ".claude" / relative)
    linked(paths["codex"] / "config.toml", root / ".config/codex/config.toml")
    linked(paths["fas"] / "config.cue", root / ".config/fas/config.cue")
    require("henia" not in targets.get("omp", {}).get("sources", {}), "OMP must read the Claude deployment")
    print("local configuration coexists with compiled output")


def check_lock(root: Path) -> None:
    entries = [
        entry
        for name in ("phora.lock", "phora.local.lock")
        if (root / name).exists()
        for entry in tomllib.loads((root / name).read_text())["sources"]
    ]
    lock = {"sources": entries}
    package = [entry for entry in entries if entry["name"] == "tropos" and not entry.get("instance")]
    require(len(package) == 1, "Tropos must be locked once")
    snapshot = [entry for entry in entries if entry.get("instance") and entry["name"].endswith("%tropos")]
    require(
        len(snapshot) == 1 and snapshot[0]["commit"] == package[0]["commit"],
        "The prepared snapshot must use the package pin",
    )
    export = tomllib.loads((root / ".tropos/phora.toml").read_text())
    loqui = [entry for entry in lock["sources"] if entry.get("instance") and entry["git"] == export["sources"]["loqui"]["git"]]
    require(len(loqui) == 1 and bool(loqui[0]["commit"]), "Loqui must be pinned once as a Tropos dependency")
    require(any((root / ".tropos/skills/loqui/reference/loqui").rglob("README.md")), "Loqui is missing from the prepared package")
    print("Tropos: one package pin prepared in .tropos")
    print("Loqui: one transitive pin inside the package")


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
