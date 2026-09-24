#!/usr/bin/env python3
"""Assert Phora deployed the Tropos package's Henia build output."""

from __future__ import annotations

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


def henia_takes(targets: dict) -> dict[str, list[tuple[str, str]]]:
    takes = {}
    for name, target in targets.items():
        binding = target.get("sources", {})
        if not isinstance(binding, dict) or "henia" not in binding:
            continue
        entries = []
        for entry in binding["henia"]["take"]:
            require(isinstance(entry, dict) and len(entry) == 1, f"{name}: henia takes renames only")
            [(source, destination)] = entry.items()
            entries.append((source, destination))
        takes[name] = entries
    return takes


def copied(path: Path) -> None:
    require(path.is_file() and not path.is_symlink(), f"{path}: expected a copied file")


def linked(path: Path, original: Path) -> None:
    require(path.is_symlink() and path.resolve() == original.resolve(), f"{path}: expected a link to {original}")
    require(path.read_bytes() == original.read_bytes(), f"{path}: bytes differ")
    require((path.stat().st_mode & 0o777) == (original.stat().st_mode & 0o777), f"{path}: mode differs")


def check(root: Path) -> None:
    targets, paths = deployment(root)
    takes = henia_takes(targets)
    require({"claude", "codex", "pi"} <= takes.keys(), "Claude, Codex and Pi must deploy Henia output")
    for name, entries in sorted(takes.items()):
        for source, destination in entries:
            deployed = paths[name] / destination
            if source.endswith("/"):
                files = [p for p in deployed.rglob("*") if p.is_file()]
                require(bool(files), f"{name}: nothing deployed from {source}")
            else:
                copied(deployed)
        print(f"{name}: Henia slice deployed")
    for tool in ("peer", "issue"):
        copied(paths["bin"] / tool)
        require(os.access(paths["bin"] / tool, os.X_OK), f"{tool}: helper is not executable")
    rules = [p for p in (paths["fas"] / "rules").rglob("*") if p.is_file()]
    require(bool(rules), "FAS rules are missing")
    print("fas: rules deployed from the Tropos pin")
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
    package = [entry for entry in entries if entry["name"] == "tropos" and not entry.get("instance")]
    require(len(package) == 1, "Tropos must be locked once")
    loqui = [entry for entry in entries if entry.get("instance") and entry["name"].endswith("%loqui")]
    require(len(loqui) == 1 and bool(loqui[0]["commit"]), "Loqui must be pinned once as a Tropos dependency")
    henia = [entry for entry in entries if entry["name"] == "henia"]
    require(
        len(henia) == 1 and henia[0]["resolved"] == "build" and henia[0].get("build", "").startswith("blake3:"),
        "Henia must be locked once as a build",
    )
    print("Tropos: one package pin")
    print("Loqui: one transitive pin inside the package")
    print("Henia: one build pin")


if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve()
    if "--lock" in sys.argv[2:]:
        check_lock(root)
    else:
        check(root)
