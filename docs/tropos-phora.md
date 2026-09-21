# Tropos in the shared Phora home

Tropos's `phora.toml` advertises canonical sources and its Loqui dependency.
Dotfiles's `phora.toml` declares one `tropos` source at `~/projects/tropos`,
selects `prototype/henia-phora`, and associates its Henia build with that source:

```toml
[sources.tropos]
path = "~/projects/tropos"
branch = "prototype/henia-phora"
transitive = true
build = { run = "bin/phora-tropos --build-only", output = ".phora-shadow/tropos/source/.henia/packages/tropos" }
```

Phora passes the declared source and ref to the build command, then resolves the
compiled package. `phora.local.toml` explicitly imports it into each
selected target and sets the destination.

```sh
cp phora.local.example.toml phora.local.toml
bin/phora-tropos
scrut test tests/scrut/dotfiles.md
```

The manifest selects the Tropos input; the builder reads committed Loqui guides
from `~/projects/loqui`. The selected Tropos commit is exported to
`.phora-shadow/tropos/source` and built there; source checkouts retain their
branches and local edits. The command runs Phora, artifact smoke checks, and a
frozen replay with integrity verification. `phora update tropos --fast-forward`
runs the declared source build before resolving imports and updates the package pin. Use `phora sync --frozen --no-hooks` to replay pins.

| Consumer | Location in `.phora-shadow/home` |
| --- | --- |
| Claude Code | `.claude/skills`, `.claude/agents`, `.claude/CLAUDE.md` |
| Codex | `.codex/skills`, `.codex/agents`, `.codex/AGENTS.md` |
| Pi | `.pi/agent/skills`, `.pi/agent/agents`, `.pi/agent/AGENTS.md` |
| OMP | Uses the Claude deployment through its configured native provider |
| Helpers | `.local/bin/peer`, `.local/bin/issue` |

Henia produces different native text for each harness. One compiled Git package
holds those variants as refs. Claude imports `["tropos"]`; Codex and Pi use
`imports = [{ source = "tropos", branch = "codex" }]` (or `"pi"`). Each ref
exports its own files and its Loqui dependency through relative targets.
Phora installs Loqui transitively under
`skills/loqui/reference/loqui`, with no Loqui or dependency-export source in
dotfiles. Build directories, caches, state and lock files remain local.

Scrut checks all 25 skills per deployed harness, every compiled byte and mode,
Loqui hashes and pins, helper links, native instructions, and coexistence with
local Claude skills and Pi settings. Configuration paths retain their identity,
including `.config/codex`. There is one deployment home and one Phora state.

Requires Python 3.12+, Git, Scrut, `yq` v4, Henia on PATH (or
`.phora-shadow/tropos/bin/henia`), and Phora with source builds, explicit local package imports and import ref selection.
The first sync may fetch the public Loqui pin. No live-home deployment, service
activation or model session is performed.
