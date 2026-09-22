# Build Tropos directly from its checkout

[phora.toml](../phora.toml) declares Tropos at `~/projects/tropos`, selecting
`prototype/henia-phora`. Builds read that branch's existing worktree at
`~/projects/tropos/.worktrees/henia-phora`. This preserves the unrelated branch
and local edits in the main checkout.

Tropos advertises its sources and a relative target for its Loqui dependency.
The local consumer imports that dependency into the Tropos worktree:

```toml
[targets.tropos]
phase = "prepare"
path = "~/projects/tropos/.worktrees/henia-phora"
imports = ["tropos"]
```

After Loqui is ready, the root hook builds directly from the checkout:

```toml
[hooks]
post_prepare = "henia --config ~/projects/tropos/.worktrees/henia-phora/henia.toml build ~/projects/tropos/.worktrees/henia-phora --output .henia"
post_sync = "scrut test tests/scrut/tropos.md"
```

Henia reads the checkout's current files, including local edits, and atomically
publishes dotfiles' `.henia/<harness>` directories. Phora deploys those outputs
beside local configuration. Claude and Codex receive skills; OMP reads Claude.
Pi configuration uses `.pi/agent`; Henia also generates Pi and OMP artifacts.

## Local deployment

Use Phora with preparation support, Henia and Scrut. Keep the root shared/local
config pair. The committed local example uses ordinary `~` destinations; the
active probe selection keeps harness destinations in a temporary home.
Cache and registry paths use Phora defaults.

```bash
phora sync --prune
scrut test tests/scrut/tropos-lifecycle.md
```

When changing the committed dependency catalog, advance its pin explicitly:

```bash
phora update tropos --fast-forward --prune
```

For testing, filesystem confinement permits writes to the temporary home,
Phora state, Tropos's ignored `skills/loqui/reference/loqui` dependency, dotfiles'
`.henia` output and lockfiles. Canonical Tropos files stay read-only.
Scrut checks generated links, resources, executable helpers and the selected
local worktree. Frozen replay uses the cached dependency pins and existing
`.henia` output; `phora verify` checks the copied Loqui dependency.
