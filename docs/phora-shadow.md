# Phora shadow deployment

`phora.toml` has one source and target per program. Each `.config/<program>` source is rooted at that directory and deploys directly to `.phora-shadow/home/.config/<program>`. There are no path aliases or generic `home` target. The two inline tables keep the declarations compact.

Source contents, recursive selection, flat layout and collapse use Phora defaults. Explicit selections limit the non-XDG programs and command directory; explicit `collapse = false` preserves file links where directories also hold unmanaged files. `deploy = "link"` is required because Phora defaults to copies. FAS reads its rules from `~/projects/tropos`.

Codex configuration now lands under `.config/codex`, launchd definitions under `.config/launchd`, and the iTerm script under `.config/iterm2/autolaunch`. These are intentional changes from Dotter's destinations. This probe checks deployment; it does not configure Codex's runtime home, load launch agents, or activate iTerm automation.

`bin/phora-shadow` compares this manifest against the active Dotter deployment in a fresh, isolated directory. Dotter supplies the expected inventory independently. Its `.config/` sources keep their repository-relative paths in the expected deployment; the report lists these destination changes. The test does not generate or rewrite the Phora configuration.

Run from the migration worktree:

```sh
export UV_CACHE_DIR=/private/tmp/phora-shadow-tools
uv run --script bin/phora-shadow run --reference "$HOME/dotfiles"
```

Edit `phora.toml` directly when a package mapping changes. The probe writes only its source snapshots, path overrides and evidence into ignored temporary output.

The runner prints the retained shadow root and report path. A nonzero exit means a projection difference, changed reference, or failed lifecycle check; inspect `report.md` and `comparison.json`. Do not use bare `phora sync` for validation: it lacks the runner's snapshots and filesystem confinement.

## Evidence

The comparison covers logical destinations, resolved source identities, content hashes, file modes, directory-link boundaries, and the Dotter cache's managed artifacts for these programs. Legacy Tropos skills, agents, instructions and helpers are excluded: the separate canonical probe owns them. Unmanaged entries within mapped directories and Codex's `.system` skills are copied into the shadow and checked for preservation.

A second sync checks both target contents and Phora's ownership listing. Separate fixture repositories exercise link/copy updates, executable modes, removals, drift, and foreign-file conflicts. Linked sources are hashed by the comparator because native `phora verify` skips their contents.

Function-based regression checks:

```sh
uv run --script tests/test_phora_shadow.py
```

The Scrut smoke test checks source/target pairing, alias-free config paths and a complete isolated deployment:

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

Use the separate [Tropos probe](tropos-phora.md) to deploy the Henia migration and its transitive Loqui dependency for all four harnesses. It has independent state and a dedicated probe home.
