#!/usr/bin/env python3
"""Assert Phora deployed the Henia build Tropos offers."""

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


def harness_offers(targets: dict) -> dict[str, tuple[str, list[tuple[str, str]]]]:
    offers = {}
    for name, target in targets.items():
        sources = target.get("sources", {})
        binding = sources.get("tropos") if isinstance(sources, dict) else None
        if not isinstance(binding, dict) or binding.get("offer") not in {"claude", "codex", "pi"}:
            continue
        entries = []
        for entry in binding.get("take", []):
            require(isinstance(entry, dict) and len(entry) == 1, f"{name}: harness takes rename only")
            [(source, destination)] = entry.items()
            entries.append((source, destination))
        offers[name] = (binding["offer"], entries)
    return offers


def copied(path: Path) -> None:
    require(path.is_file() and not path.is_symlink(), f"{path}: expected a copied file")


def linked(path: Path, original: Path) -> None:
    require(path.is_symlink() and path.resolve() == original.resolve(), f"{path}: expected a link to {original}")
    require(path.read_bytes() == original.read_bytes(), f"{path}: bytes differ")
    require((path.stat().st_mode & 0o777) == (original.stat().st_mode & 0o777), f"{path}: mode differs")


def check(root: Path) -> None:
    targets, paths = deployment(root)
    offers = harness_offers(targets)
    require(
        {offers[name][0] for name in ("claude", "codex", "pi") if name in offers} == {"claude", "codex", "pi"},
        "Claude, Codex and Pi must bind their Tropos harness offers",
    )
    for name, (offer, entries) in sorted(offers.items()):
        for _, destination in entries:
            copied(paths[name] / destination)
        if not entries:
            files = [p for p in paths[name].rglob("*") if p.is_file() and not p.is_symlink()]
            require(bool(files), f"{name}: nothing deployed from the {offer} offer")
        print(f"{name}: {offer} harness deployed")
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
    require("tropos" not in targets.get("omp", {}).get("sources", {}), "OMP must read the Claude deployment")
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
    loqui = {entry["commit"] for entry in entries if entry.get("instance") and entry["name"].endswith("%loqui")}
    require(len(loqui) == 1 and all(loqui), "Loqui must be pinned at one commit inside the package")
    builds = [entry for entry in entries if entry["name"].endswith("%harnesses")]
    require(
        bool(builds)
        and all(entry["resolved"] == "build" and entry.get("build", "").startswith("blake3:") for entry in builds)
        and len({entry["commit"] for entry in builds}) == 1,
        "the Henia build must lock one output for every harness offer",
    )
    print("Tropos: one package pin")
    print("Loqui: one transitive commit inside the package")
    print("Henia: one build output")


if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve()
    if "--lock" in sys.argv[2:]:
        check_lock(root)
    else:
        check(root)
