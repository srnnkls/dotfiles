# Phora deployment

One root config pair deploys program configuration and the compiled Tropos harnesses. Each tool owns one concern:

| Concern | Owner |
|---|---|
| Package contents, the Loqui dependency, compilation rules (`henia.toml`, profiles) | Tropos |
| Fetching, pinning, preparing inputs, deploying and pruning | Phora |
| Compiling an input directory into per-harness trees, atomic publication | Henia |
| Input and output locations, harness selection, destinations, step order | dotfiles |

Two ignored directories carry the build, each reconciled by its owner:

- `.tropos/` is Henia's input: a Phora prepare target importing the pinned Tropos package, including Loqui under `skills/loqui/reference/loqui` and the FAS rules.
- `.henia/` is Henia's output: `claude/`, `codex/` and `pi/` trees, replaced on every build.

```toml
[hooks]
post_prepare = "henia build .tropos --output .henia --clean --harness claude,codex,pi"
post_sync = "scrut test tests/scrut/tropos.md"

[targets.tropos]
phase = "prepare"
path = ".tropos"
imports = ["tropos"]
```

Henia reads `.tropos/henia.toml`. The `henia` source links slices of `.henia/` into program targets through `take` renames: `claude/` into `~/.claude`, `codex/` into `~/.codex`, `pi/` into `~/.pi/agent`, and the `peer` and `issue` scripts into `~/.local/bin`. The `fas` target combines `.config/fas` with the `fas-rules` slice of `.tropos/rules`, placed under `rules/`, so rules and skills share one pin. OMP reads the Claude deployment.

## Local deployment

Copy the example and select programs by keeping their targets:

```sh
cp phora.local.example.toml phora.local.toml
phora sync --prune
scrut test tests/scrut/tropos-lifecycle.md
```

Programs deployed unchanged from `.config/<program>` to `~/.config/<program>` share the `config` source and one `~/.config` target; a machine selects them by listing `<program>/` in that target's `take`. Programs composed with another source (FAS) or read from a fixed location keep their own source and target: Codex reads `~/.codex`, launchd definitions land in `~/Library/LaunchAgents`, and the iTerm script is re-rooted into `~/.config/iterm2/AppSupport/Scripts/AutoLaunch`. Deployment does not load launch agents. Claude publishes its whole `.claude` tree with `collapse = false`, so local files and compiled skills coexist. Other explicit `collapse = false` bindings preserve directories shared with unmanaged files.

Syncs build the locked Tropos commit. Advance it explicitly:

```sh
phora update tropos --fast-forward --prune
```

For uncommitted Tropos edits, point the source at a working tree in `phora.local.toml`:

```toml
[sources.tropos]
path = "~/projects/tropos/.worktrees/henia-phora"
deploy = "link"
```

Phora then prepares the live files while Loqui stays pinned. Remove the override and run `phora sync --prune` to return to the pin.

`tests/scrut/tropos.md` checks the deployment: every mapped Henia leaf is a link with the source's bytes and mode, FAS rules link from the prepared package, and local configuration coexists. `tests/scrut/tropos-lifecycle.md` checks the pins and a byte-identical frozen replay. Tropos checks its compiled content in its own repository.

Native projection semantics: [Phora](https://github.com/srnnkls/phora).
