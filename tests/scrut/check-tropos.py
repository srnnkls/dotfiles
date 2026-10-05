#!/usr/bin/env python3
"""Assert henia installed Tropos beside the local configuration Phora deploys."""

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


def copied(path: Path) -> None:
    require(path.is_file() and not path.is_symlink(), f"{path}: expected a copied file")


def linked(path: Path, original: Path) -> None:
    require(path.is_symlink() and path.resolve() == original.resolve(), f"{path}: expected a link to {original}")
    require(path.read_bytes() == original.read_bytes(), f"{path}: bytes differ")
    require((path.stat().st_mode & 0o777) == (original.stat().st_mode & 0o777), f"{path}: mode differs")


def check(root: Path) -> None:
    targets, paths = deployment(root)
    for name, target in targets.items():
        binding = target.get("sources", {}).get("tropos") if isinstance(target.get("sources"), dict) else None
        require(
            not isinstance(binding, dict) or binding.get("offer") is None,
            f"{name}: Phora must not deploy Tropos harness offers; henia install does",
        )
    install = tomllib.loads((root / ".config/henia/henia.toml").read_text()).get("install", {})
    state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "henia/install"
    homes = {
        "claude": os.environ.get("CLAUDE_CONFIG_DIR") or "~/.claude",
        "codex": os.environ.get("CODEX_HOME") or "~/.codex",
        "pi": "~/.pi/agent",
    }
    for name, home in homes.items():
        require(install.get(name, {}).get("enabled", True), f"henia must install the {name} harness")
        target = Path(install.get(name, {}).get("path", home)).expanduser().resolve()
        require(target == paths[name], f"{name}: henia installs into {target}, Phora deploys into {paths[name]}")
        copied(target / "skills/henia/SKILL.md")
        require((state / f"{name}.json").is_file(), f"{name}: henia has no install record")
        print(f"{name}: henia install deployed")
    for tool in ("peer", "issue"):
        require((paths["bin"] / tool).is_file(), f"{tool}: helper is missing")
        require(os.access(paths["bin"] / tool, os.X_OK), f"{tool}: helper is not executable")
    print("bin: peer and issue helpers deployed from Tropos")
    rules = [p for p in (paths["fas"] / "rules").rglob("*") if p.is_file()]
    require(bool(rules), "FAS rules are missing")
    print("fas: rules deployed from Tropos")
    for relative in (p.relative_to(root / ".claude") for p in (root / ".claude").rglob("*") if p.is_file()):
        linked(paths["claude"] / relative, root / ".claude" / relative)
    linked(paths["codex"] / "config.toml", root / ".config/codex/config.toml")
    linked(paths["fas"] / "config.cue", root / ".config/fas/config.cue")
    require("tropos" not in targets.get("omp", {}).get("sources", {}), "OMP must read the Claude deployment")
    require(install.get("omp", {}).get("enabled") is False, "OMP must read the Claude install, not its own")
    require(not (state / "omp.json").exists(), "henia must not install into OMP")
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
    henia = tomllib.loads((root / ".config/henia/henia.lock").read_text())["sources"]
    require(len([entry for entry in henia if entry["name"] == "tropos"]) == 1, "henia must pin Tropos once")
    print("Tropos: one package pin")
    print("henia: one Tropos pin")


if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve()
    if "--lock" in sys.argv[2:]:
        check_lock(root)
    else:
        check(root)
