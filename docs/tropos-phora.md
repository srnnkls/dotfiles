# Build before deployment

The root [phora.toml](../phora.toml) advertises program sources, Tropos from
`~/projects/tropos` at `prototype/henia-phora`, and `.henia/<harness>` outputs.
The adjacent local file chooses every destination, including the preparation target:

```toml
[targets.tropos]
phase = "prepare"
path = ".phora-shadow/tropos/source"
imports = ["tropos"]
```

Phora stages the selected Tropos commit and its transitive Loqui dependency,
then runs the root hook before resolving generated sources:

```toml
[hooks]
post_prepare = "henia --config .phora-shadow/tropos/source/henia.toml build .phora-shadow/tropos/source --output .henia"
post_sync = "scrut test tests/scrut/tropos.md"
```

One sync owns preparation, generation, deployment and smoke testing. All config
stays in the root shared/local pair, with one registry and one set of pins.
The selected Tropos branch is read without switching its checkout or changing
local edits. OMP uses Claude's deployed skills; Pi uses `.pi/agent`.

## Shadow deployment

Use Phora with `phase = "prepare"` / `post_prepare` support, Henia, Scrut and yq:

```bash
cp phora.local.example.toml phora.local.toml
phora sync --prune
scrut test tests/scrut/tropos-lifecycle.md
```

Every destination in the example is inside this repository. Edit an existing
local selection in place instead of recopying the example. Validation must run
under filesystem confinement to the shadow trees; do not target the real home.

Henia's `clean = true` publishes `.henia/<harness>` after a successful build and
removes stale output. Canonical inputs stay outside that clean output directory.
Incomplete preparation or a failing compiler prevents the deployment phase.
Prepared inputs and their new pins remain available for retry; unvisited output
pins remain unchanged. Hook side effects are not rolled back.

Deployment links generated files beside local program configuration in
`.phora-shadow/home`. Codex settings retain `.config/codex`; its skills use
`.codex`. Helpers link directly to compiled skill resources.

Ordinary sync preserves canonical pins. To advance Tropos and remove dropped
inputs and generated links in one run:

```bash
phora update tropos --fast-forward --prune
```

Scrut checks the complete deployed inventory, executable modes, helper links,
local configuration coexistence, the selected Tropos commit and one transitive
Loqui pin. Frozen replay uses the cache and skips hooks; linked outputs still
require `.henia`. `phora verify` checks staged copies, while Scrut checks output
links and their contents. These checks do not start models or deploy to the real home.
