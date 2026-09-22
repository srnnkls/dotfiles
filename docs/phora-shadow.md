# Testing Phora deployment

`phora.toml` advertises program sources, the selected Tropos branch, and `.henia/<harness>` outputs. The adjacent local file chooses program destinations and marks the Tropos input target `phase = "prepare"`. Phora prepares transitive Loqui in the Tropos checkout, runs Henia there through `post_prepare`, then deploys generated files and runs Scrut through `post_sync`. There is one root config pair and one set of pins. Henia reads `~/projects/tropos/.worktrees/henia-phora` directly; cache and registry paths use Phora defaults. Temporary test state stays outside the repository.

The committed example uses ordinary home destinations. Copy it only when configuring
a deployment; for testing, redirect the local targets to a temporary home:

```sh
cp phora.local.example.toml phora.local.toml
```

Each `.config/<program>` source deploys directly to `~/.config/<program>`. There are no path aliases or generic `home` target. The example overrides the shared FAS repository with `~/projects/tropos`; machine-specific checkout paths stay local.

Source contents, recursive selection, flat layout and collapse use Phora defaults. Claude publishes its whole `.claude` tree, including its constitution, rules and local skills. Its local binding keeps `collapse = false`: collapsing `skills/` skips the directory when Tropos skills already occupy it, whereas file links let both coexist. Other explicit `collapse = false` bindings preserve directories shared with unmanaged files. `deploy = "link"` is required because Phora defaults to copies.

Codex configuration now lands under `.config/codex`, launchd definitions under `.config/launchd`, and the iTerm script under `.config/iterm2/autolaunch`. These are intentional changes from Dotter's destinations. This probe checks deployment; it does not configure Codex's runtime home, load launch agents, or activate iTerm automation.

`bin/phora-shadow` tests `phora.toml` with its adjacent `phora.local.example.toml` in a fresh, isolated directory; it does not depend on a user's private deployment selection. Dotter supplies the expected inventory independently for existing programs. Its `.config/` sources keep their repository-relative paths in the expected deployment; the report lists these destination changes. Claude is checked against its entire repository source tree. The test does not generate or rewrite the checked-in configuration.

Run from the migration worktree:

```sh
export UV_CACHE_DIR=/private/tmp/phora-shadow-tools
uv run --script bin/phora-shadow run --reference "$HOME/dotfiles"
```

Edit the root source catalog and local deployment file when changing programs. Update the adjacent local example when changing the home layout. The probe writes only its source snapshots, local bindings, path overrides and evidence into ignored temporary output.

The runner prints the retained shadow root and report path. A nonzero exit means a projection difference, changed reference, or failed lifecycle check; inspect `report.md` and `comparison.json`. Do not use bare `phora sync` for validation: it lacks the runner's snapshots and filesystem confinement.

## Evidence

The comparison covers logical destinations, resolved source identities, content hashes, file modes, directory-link boundaries, the Dotter cache's managed artifacts for these programs and the complete Claude source tree. The Dotter comparison selects the local configuration bindings; the combined-home Tropos smoke checks verify skills, agents, instructions and helpers. Unmanaged entries within mapped directories and Codex's `.system` skills are copied into the shadow and checked for preservation.

A second sync checks both target contents and Phora's ownership listing. Separate fixture repositories exercise link/copy updates, executable modes, removals, drift, and foreign-file conflicts. Linked sources are hashed by the comparator because native `phora verify` skips their contents.

Function-based regression checks:

```sh
uv run --script tests/test_phora_shadow.py
```

The Scrut smoke test checks shared/local separation, source/target pairing, alias-free config paths and a complete isolated deployment:

```sh
scrut test tests/scrut/dotfiles.md
```

## Isolation and scope

Deployment runs under macOS `sandbox-exec`, with network access denied and writes limited to a fresh `/private/tmp/phora-shadow-*` directory. Destination roots, source snapshots, cache, registry, temporary files, and fixture Git repositories stay there. Existing directory permissions are reproduced without changing the live directories.

Local source edits are captured in isolated snapshots. Git commits occur only in those fixture repositories. `.git` and `.worktrees` administrative trees are excluded from source-content comparisons.

The runner does not load launch agents, execute shell startup files, install workstation tools, trust repositories, regenerate peer routes, or perform a live cutover. Existing generated files and external-reference links are compared as deployed artifacts. Operational activation remains a separate approval gate.

Shadow roots contain private configuration snapshots. Keep them private; use `trash <shadow-root>` when they are no longer needed. Do not publish their contents.

Native projection semantics: [Phora](https://github.com/srnnkls/phora).

## Canonical Tropos packages

The [Tropos deployment](tropos-phora.md) builds the canonical source with Henia and deploys it alongside these dotfiles at the destinations in `phora.local.toml`. Loqui follows the single transitive Tropos source; OMP reuses Claude.
