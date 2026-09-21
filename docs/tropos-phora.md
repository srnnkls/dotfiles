# Build before deployment

The root [phora.toml](../phora.toml) declares program sources and generated
`.henia/claude`, `.henia/codex`, and `.henia/pi` sources. Its `pre_sync` hook
acquires canonical inputs and runs Henia before Phora resolves the generated
sources. The same sync then deploys them; `post_sync` runs Scrut.

```toml
[hooks]
pre_sync = """
phora -C .phora/tropos sync --fast-forward &&
henia --config .phora-shadow/tropos/source/henia.toml build .phora-shadow/tropos/source --output .henia
"""
post_sync = "scrut test tests/scrut/tropos.md"
```

The [input source](../.phora/tropos/phora.toml) selects `~/projects/tropos` at
`prototype/henia-phora`, with `transitive = true`. Its local overlay imports
Tropos into `.phora-shadow/tropos/source`. Phora reads the committed branch and
acquires Loqui once through Tropos's manifest. The real checkout retains its
branch and uncommitted edits. There is no nested deployment call or shell `cd`.

## Shadow deployment

With Henia, Phora with `-C` support, Scrut and yq on PATH:

```bash
cp phora.local.example.toml phora.local.toml
cp .phora/tropos/phora.local.example.toml .phora/tropos/phora.local.toml
phora sync --prune --fast-forward
scrut test tests/scrut/tropos-lifecycle.md
```

Shared configs advertise sources. Ignored local configs choose the input staging
location and program destinations. Both examples deploy only inside this repo.
Edit existing local selections in place instead of recopying the examples.

Henia's `clean = true` publishes `.henia/<harness>` only after a successful build
and removes stale artifacts. Input acquisition or compilation failure stops the
outer sync before deployment or pruning. Deployment links the generated files
beside local configuration in `.phora-shadow/home`. Codex settings retain
`.config/codex`; its skills use `.codex`. Pi uses `.pi/agent`. OMP reads Claude
natively and needs no duplicate installation. Helpers link to compiled resources.

Ordinary sync preserves the canonical pins. To advance Tropos and Loqui:

```bash
phora -C .phora/tropos update --fast-forward
phora sync --prune --fast-forward
```

Scrut checks every compiled file and executable mode, native metadata and
instructions, helper links, local configuration coexistence, Tropos's selected
commit and the single transitive Loqui pin. Frozen replay uses cached canonical
pins and skips hooks; linked outputs still require `.henia`. `phora verify`
checks copied inputs, while Scrut checks linked output contents. These tests do
not start models or deploy to the real home.
