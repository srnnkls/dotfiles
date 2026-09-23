# Program targets in the local Phora home

The shared file names Henia's input and output; the local deployment selects
programs. XDG configuration directories keep their repository paths, with no
leaf aliases, except where the program reads a fixed location: Codex reads
`~/.codex`, launchd `~/Library/LaunchAgents`, and iTerm its AutoLaunch folder. One Henia source
supplies Claude, Codex and helpers by slice; OMP reads Claude in the same home.

```scrut
$ UV_CACHE_DIR=/private/tmp/phora-shadow-tools uv run --offline --python 3.12 - "$TESTDIR/../.." <<'PY'
> from pathlib import Path
> import sys, tomllib
> root = Path(sys.argv[1])
> config = tomllib.loads((root / "phora.toml").read_text())
> local = tomllib.loads((root / "phora.local.example.toml").read_text())
> assert config["targets"] == {"tropos": {"phase": "prepare", "path": ".tropos", "imports": ["tropos"]}}
> assert "paths" not in config and "paths" not in local and "tropos" not in local["targets"]
> assert config["sources"]["tropos"]["transitive"] is True
> assert config["sources"]["henia"] == {"path": "./.henia", "deploy": "link"}
> assert config["sources"]["fas-rules"]["path"] == "./.tropos"
> hook = config["hooks"]["post_prepare"]
> assert hook.startswith("henia build .tropos --output .henia ") and "~" not in hook and " /" not in hook
> assert "include" not in config["sources"]["claude"]
> assert not any(name.startswith("tropos-") for name in config["sources"])
> assert "codex-skills" not in local["targets"] and "home" not in local["targets"]
> native = {"codex": "~/.codex", "launchd": "~/Library/LaunchAgents"}
> for name, source in config["sources"].items():
>     if name in {"tropos", "henia", "fas-rules"}:
>         continue
>     target = local["targets"][name]
>     assert name in target["sources"]
>     if isinstance(target["sources"], dict) and name != "iterm2":
>         assert "take" not in target["sources"][name]
>     root = source.get("root", "")
>     if root.startswith(".config/"):
>         assert root == f".config/{name}"
>         assert target["path"] == native.get(name, f"~/{root}")
> for name in ("claude", "codex", "bin"):
>     assert "take" in local["targets"][name]["sources"]["henia"]
> assert "henia" not in local["targets"]["omp"]["sources"]
> assert local["targets"]["pi"]["sources"] == {"pi": {"collapse": False}}
> print("shared sources, local program targets and identity config paths OK")
> PY
shared sources, local program targets and identity config paths OK
```

The deployment runs under `sandbox-exec`, confined to a fresh temporary home.
The reference checkout is read only. A failing lifecycle or preservation check
causes the runner to exit unsuccessfully.

```scrut
$ UV_CACHE_DIR=/private/tmp/phora-shadow-tools uv run --offline --script "$TESTDIR/../../bin/phora-shadow" run --reference "$HOME/dotfiles" > probe.log && sed -n '/Projection differences:/p; /Live changes:/p; /Idempotent targets/p; /Unmanaged paths preserved:/p; /Projection gate:/p' probe.log
Projection differences: 0
Live changes: 0
Idempotent targets and ownership: True
Unmanaged paths preserved: True
Projection gate: PASS
```
