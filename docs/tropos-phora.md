# Build before deployment

The root [phora.toml](../phora.toml) advertises program sources, Tropos from
`~/projects/tropos` at `prototype/henia-phora`, and `.henia/<harness>` outputs.
The adjacent local file chooses destinations, including the preparation target:

```toml
[targets.tropos]
phase = "prepare"
path = "resources/tropos"
imports = ["tropos"]
```

Phora prepares the selected Tropos commit and its transitive Loqui dependency,
then runs the root hook before resolving generated sources:

```toml
[hooks]
post_prepare = "henia --config resources/tropos/henia.toml build resources/tropos --output .henia"
post_sync = "scrut test tests/scrut/tropos.md"
```

One sync owns preparation, generation, deployment and smoke testing. Configuration
stays in the root shared/local pair. Cache and registry use Phora's default
locations; the repository contains only prepared inputs, compiled output and pins.
The selected branch is read without switching the Tropos checkout or changing
local edits. Claude and Codex receive compiled skills; OMP reads Claude natively.
Pi configuration deploys to `.pi/agent`; Henia also produces Pi and OMP artifacts.

## Local deployment

Use Phora with `phase = "prepare"` / `post_prepare` support, Henia and Scrut.
The committed example uses ordinary `~` destinations. Before testing, copy it to
`phora.local.toml` and replace home destinations with paths in a fresh temporary
home. Keep the preparation target at `resources/tropos`. Edit an existing local
selection in place instead of recopying the example.

```bash
phora sync --prune
scrut test tests/scrut/tropos-lifecycle.md
```

For isolated tests, set `XDG_CACHE_HOME` and `XDG_STATE_HOME` to empty temporary
directories. Use filesystem confinement to allow writes only to that test home,
state, `resources/tropos`, `.henia` (including its atomic build directories), and
the root lockfiles. Smoke checks resolve destinations from `phora.local.toml`;
they do not require a particular test-home layout or preexisting generated files.
The active local selection on this probe branch remains pointed at a temporary home.

Henia's `clean = true` publishes `.henia/<harness>` after a successful build and
removes stale output. Canonical inputs stay outside that clean output directory.
Incomplete preparation or a failing compiler prevents deployment. Prepared inputs
and their pins remain available for retry; unvisited output pins remain unchanged.
Hook side effects are not rolled back.

Each `.config/<program>` keeps its identity path. Codex skills use `.codex`;
helpers link directly to compiled skill resources. Unmanaged files may coexist
with deployed skills.

Ordinary sync preserves canonical pins. To advance Tropos and remove dropped
inputs and generated links in one run:

```bash
phora update tropos --fast-forward --prune
```

Scrut checks the deployed inventory, executable modes, helper links, local
configuration coexistence, the selected Tropos commit and one transitive Loqui
pin. Frozen replay skips hooks and requires existing `.henia` output. A normal
sync rebuilds missing inputs and output. `phora verify` checks prepared copies;
Scrut checks output links and their contents. These checks do not start models.
