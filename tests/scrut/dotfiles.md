# Program targets in the local Phora home

Shared sources have no active targets. The local deployment selects programs.
XDG configuration directories keep their repository paths, with no leaf aliases.
One Tropos source supplies Claude and Codex; OMP reads Claude in the same home.

```scrut
$ UV_CACHE_DIR=/private/tmp/phora-shadow-tools uv run --offline --python 3.12 - "$TESTDIR/../.." <<'PY'
> from pathlib import Path
> import sys, tomllib
> root = Path(sys.argv[1])
> config = tomllib.loads((root / "phora.toml").read_text())
> local = tomllib.loads((root / "phora.local.example.toml").read_text())
> assert "targets" not in config and "paths" not in config and "paths" not in local
> assert "include" not in config["sources"]["claude"]
> assert "home" not in local["targets"] and "omp" not in local["targets"]
> assert config["sources"]["tropos"]["transitive"] is True
> assert local["targets"]["tropos"]["phase"] == "prepare"
> assert local["targets"]["tropos"]["imports"] == ["tropos"]
> assert "henia" in config["hooks"]["post_prepare"] and "cd " not in config["hooks"]["post_prepare"]
> for name, source in config["sources"].items():
>     if name in {"tropos", "peer", "issue"} or name.startswith("tropos-"):
>         continue
>     target = local["targets"][name]
>     assert name in target["sources"]
>     if isinstance(target["sources"], dict):
>         assert "take" not in target["sources"][name]
>     root = source.get("root", "")
>     if root.startswith(".config/"):
>         assert root == f".config/{name}"
>         assert target["path"] == f"~/{root}"
> for harness, name, path in [("claude", "claude", ".claude"), ("codex", "codex-skills", ".codex")]:
>     target = local["targets"][name]
>     assert target["path"] == f"~/{path}"
>     assert f"tropos-{harness}" in target["sources"]
>     assert config["sources"][f"tropos-{harness}"]["path"] == f"./.henia/{harness}"
> checkout = "~/projects/tropos/.worktrees/henia-phora"
> assert local["targets"]["tropos"]["path"] == checkout
> assert f"build {checkout} --output .henia" in config["hooks"]["post_prepare"]
> assert "resources/tropos" not in config["hooks"]["post_prepare"]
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
