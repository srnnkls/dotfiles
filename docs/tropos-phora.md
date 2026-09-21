# Tropos packages in the Phora probe

The `feat/phora` branch deploys all 25 canonical Tropos skills for Claude Code,
Codex, Pi and OMP into `.phora-shadow/tropos/home`. Loqui is installed through
Tropos's transitive Phora manifest, with a separate lock entry per harness.

From this worktree:

```sh
bin/phora-tropos \
  --tropos "$HOME/projects/tropos" --ref prototype/henia-phora \
  --loqui "$HOME/projects/loqui"
scrut test tests/scrut/tropos.md tests/scrut/tropos-lifecycle.md
```

Those paths and that branch are the defaults. The runner exports the selected
commit from `~/projects/tropos` into `.phora-shadow/tropos/source`, compiles there,
and records the repository, ref and commit in `source.json`. The checkout branch
and uncommitted edits stay intact. Requires Python 3.12+, Git, Phora, Scrut,
Mike Farah's `yq` v4, and a built Henia binary (including the
reference-after-code-fences fix) in `.phora-shadow/tropos/bin/henia` or on PATH.
The Loqui checkout's committed HEAD must be published to its configured remote.
The first sync may fetch the pinned public Loqui repository; no model is called.

The runner asks Tropos to compile and validate immutable Git packages. It then
writes checkout paths, exact commit pins, and confined absolute destinations
to ignored `.phora/tropos/phora.local.toml`, and runs Phora with `--fast-forward`
and `--prune`. A post-sync Scrut hook checks every installed byte and mode,
all 25 skills, role contracts, native instructions, helpers, and the transitive
Loqui inventory. The runner checks the four transitive lock entries after Phora
persists them at the end of sync.

| Harness | Location beneath the probe home |
| --- | --- |
| Claude Code | `.claude/skills`, `.claude/agents`, `.claude/CLAUDE.md` |
| Codex | `.agents/skills`, `.agents/agents`, `.codex/AGENTS.md` |
| Pi | `.pi/agent/skills`, `.pi/agent/agents`, `.pi/agent/AGENTS.md` |
| OMP | `.omp/agent/skills`, `.omp/agent/agents`, `.omp/agent/AGENTS.md` |
| Helpers | `.local/bin/peer`, `.local/bin/issue` |

Compiled bundles and Loqui are materialized copies under Phora's integrity
tracking. Helper entrypoints are links to the selected Tropos package so their
sibling scripts and registry resolve correctly. The smoke check verifies those
links directly. The separate lifecycle test checks frozen cache replay and
`phora verify` without changing artifact bytes, modes, or link destinations.

The consumer declares only a `tropos-dependencies` import. Tropos owns its
`phora/dependencies.toml` and publishes the dependency export under
`.henia/packages/dependencies`. Its Loqui target composes under each harness's
`skills/loqui/reference/loqui`. Loqui's published guides are installed from Git;
uncommitted Loqui changes and its local third-party caches are not exported.

Cache, state and deployment remain under `.phora-shadow/tropos`. Both lock files
and the local overlay in `.phora/tropos` are ignored machine-local evidence.
The existing [Dotter-equivalence probe](phora-shadow.md) retains its own manifest
and state. This command performs no live-home cutover or launch-agent activation.
