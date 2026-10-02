# Program targets in the local Phora home

The shared file grants Henia as a mise tool, and Tropos offers its builds; the
local deployment selects programs. XDG configuration directories keep their repository paths, with no
leaf aliases, except where the program reads a fixed location: Codex reads
`~/.codex`, launchd `~/Library/LaunchAgents`, and iTerm its AutoLaunch folder. Tropos offers
supply Claude, Codex, Pi, FAS rules and helpers; OMP reads Claude in the same home.

```scrut
$ uv run --offline --python 3.12 - "$TESTDIR/../.." <<'PY'
> from pathlib import Path
> import sys, tomllib
> root = Path(sys.argv[1])
> config = tomllib.loads((root / "phora.toml").read_text())
> local = tomllib.loads((root / "phora.local.example.toml").read_text())
> assert "targets" not in config
> assert "paths" not in config and "paths" not in local and "tropos" not in local["targets"]
> tropos = config["sources"]["tropos"]
> assert tropos["transitive"] is True
> assert config["tools"]["github:srnnkls/henia"]["mise"] is True and "henia" not in config["sources"]
> rules = config["sources"]["tropos-fas"]
> assert (rules["repo"], rules["branch"]) == (tropos["repo"], tropos["branch"])
> assert rules["transitive"] is True and local["targets"]["fas-rules"]["sources"]["tropos-fas"]["offer"] == "fas"
> assert "include" not in config["sources"]["claude"]
> assert {n for n, s in config["sources"].items() if s.get("repo") == tropos["repo"]} == {"tropos", "tropos-fas"}
> assert "codex-skills" not in local["targets"] and "home" not in local["targets"]
> native = {"codex": "~/.codex", "launchd": "~/Library/LaunchAgents"}
> shared = local["targets"]["config"]
> assert config["sources"]["config"]["root"] == ".config" and shared["path"] == "~/.config"
> assert shared["sources"]["config"]["collapse"] is False
> for entry in shared["sources"]["config"]["take"]:
>     assert entry.endswith("/") and (root / ".config" / entry).is_dir()
>     assert entry.rstrip("/") not in config["sources"]
> for name, source in config["sources"].items():
>     if name in {"tropos", "tropos-fas", "config"}:
>         continue
>     target = local["targets"][name]
>     assert name in target["sources"]
>     if isinstance(target["sources"], dict) and name != "iterm2":
>         assert "take" not in target["sources"][name]
>     root = source.get("root", "")
>     if root.startswith(".config/"):
>         assert root == f".config/{name}"
>         assert target["path"] == native.get(name, f"~/{root}")
> for name, offer in {"claude": "claude", "codex": "codex", "pi": "pi", "bin": "claude"}.items():
>     assert local["targets"][name]["sources"]["tropos"]["offer"] == offer
> assert "take" in local["targets"]["bin"]["sources"]["tropos"]
> assert "tropos" not in local["targets"]["omp"]["sources"]
> print("shared sources, local program targets and identity config paths OK")
> PY
shared sources, local program targets and identity config paths OK
```
