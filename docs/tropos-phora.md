# Tropos through native Phora hooks

[phora.toml](../phora.toml) declares the canonical source directly:

```toml
[sources.tropos]
path = "~/projects/tropos"
branch = "prototype/henia-phora"
transitive = true
```

[The local staging config](../phora.local.example.toml) imports that source into
`.phora-shadow/tropos/source`. Phora reads the selected committed branch and
resolves Loqui transitively from Tropos's manifest. It leaves the real Tropos
checkout and its uncommitted edits alone.

The existing `post_sync` hook calls `henia build`, runs the native
[deployment config](../.phora/deploy/phora.toml), then runs Scrut. There is no Phora
`build` setting, helper wrapper, or generated Git package. Henia's `clean = true`
removes stale generated files and preserves the old output on compiler failure.

## Shadow deployment

With the matching Henia and Phora binaries, Scrut and yq on PATH:

```bash
cp phora.local.example.toml phora.local.toml
cp .phora/deploy/phora.local.example.toml .phora/deploy/phora.local.toml
phora update --fast-forward
scrut test tests/scrut/tropos-lifecycle.md
```

Both example local configs are confined to `.phora-shadow`. Source declarations
live in shared `phora.toml` files; ignored local files select staging and program
destinations. The two configurations express acquisition and deployment as native
Phora phases. Existing local selections should be edited in place instead of
recopying the examples.

The deployment phase links generated Claude, Codex and Pi artifacts beside local
configuration in `.phora-shadow/home`. Codex skills go to `.codex`, Codex settings
retain `.config/codex`, and Pi uses `.pi/agent`. OMP reads Claude natively and has
no duplicate installation. `peer` and `issue` helpers link to compiled resources.

`phora sync` preserves source pins. `phora update --fast-forward` advances Tropos
and its transitive dependency. Loqui is acquired once and copied by Henia into
each harness output. A compiler or dependency failure prevents deployment.

Scrut checks every generated file and executable mode, native metadata and
instruction entrypoints, helper links, local configuration coexistence, the
Tropos commit and Loqui inventory. `phora verify` checks copied canonical inputs;
Phora skips linked outputs, so their content checks belong to Scrut. Frozen
replay can reuse cached canonical pins; deployed links still need the generated
build directory. No models are invoked by these artifact tests.
