# Phora shadow deployment

`phora.toml` is the hand-maintained Phora expression of the Dotter packages. Its six sources select configuration trees recursively with `directory/` patterns. `.config/` is selected as a whole, excluding Python bytecode, macOS metadata and the proxy README; only Codex, launchd and iTerm need destination renames. Tropos sources point directly to `~/projects/tropos`. The home binding takes those trees and lists only the path renames. All seven destination roots stay inside the local probe home.

Flat layout and Tropos directory collapse use Phora defaults. `collapse = false` is explicit only for the four bindings that must preserve Dotter's individual file links: home, FAS, OpenCode and Pi. `deploy = "link"` remains explicit because Phora defaults to copies.

`bin/phora-shadow` compares this manifest against the active Dotter deployment in a fresh, isolated directory. Dotter supplies the expected inventory independently; the test does not generate or rewrite the Phora configuration.

Run from the migration worktree:

```sh
export UV_CACHE_DIR=/private/tmp/phora-shadow-tools
uv run --script bin/phora-shadow run --reference "$HOME/dotfiles"
```

Edit `phora.toml` directly when a package mapping changes. The probe writes only its source snapshots, path overrides and evidence into ignored temporary output.

The runner prints the retained shadow root and report path. A nonzero exit means a projection difference, changed reference, or failed lifecycle check; inspect `report.md` and `comparison.json`. Do not use bare `phora sync` for validation: it lacks the runner's snapshots and filesystem confinement.

## Evidence

The comparison covers logical destinations, resolved source identities, content hashes, file modes, directory-link boundaries, and the Dotter cache's complete managed-artifact inventory. Unmanaged entries within mapped directories and Codex's `.system` skills are copied into the shadow and checked for preservation.

A second sync checks both target contents and Phora's ownership listing. Separate fixture repositories exercise link/copy updates, executable modes, removals, drift, and foreign-file conflicts. Linked sources are hashed by the comparator because native `phora verify` skips their contents.

Function-based regression checks:

```sh
uv run --script tests/test_phora_shadow.py
```

## Isolation and scope

Deployment runs under macOS `sandbox-exec`, with network access denied and writes limited to a fresh `/private/tmp/phora-shadow-*` directory. Destination roots, source snapshots, cache, registry, temporary files, and fixture Git repositories stay there. Existing directory permissions are reproduced without changing the live directories.

Local source edits are captured in isolated snapshots. Git commits occur only in those fixture repositories. `.git` and `.worktrees` administrative trees are excluded from source-content comparisons.

The runner does not load launch agents, execute shell startup files, install workstation tools, trust repositories, regenerate peer routes, or perform a live cutover. Existing generated files and external-reference links are compared as deployed artifacts. Operational activation remains a separate approval gate.

Shadow roots contain private configuration snapshots. Keep them private; use `trash <shadow-root>` when they are no longer needed. Do not publish their contents.

Native projection semantics: [Phora](https://github.com/srnnkls/phora).

## Canonical Tropos packages

Use the separate [Tropos probe](tropos-phora.md) to deploy the Henia migration and its transitive Loqui dependency for all four harnesses. It has independent state and a dedicated probe home.
