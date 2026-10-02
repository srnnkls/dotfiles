# Dotfiles

Personal configuration files deployed with [phora](https://github.com/srnnkls/phora), together with the [Tropos](https://github.com/srnnkls/tropos) skills compiled by [henia](https://github.com/srnnkls/henia).

## Contents

| Config          | Description                                                                                           |
|-----------------|-------------------------------------------------------------------------------------------------------|
| `.claude/`      | [Claude Code](https://docs.anthropic.com/en/docs/agents-and-tools/claude-code/overview) configuration |
| `.config/mise/` | [mise](https://mise.jdx.dev/) global tool versions                                                    |
| `.config/fas/`  | [fas](https://github.com/srnnkls/fas) configuration; rules come from Tropos                           |
| `.config/doom/` | [Doom Emacs](https://github.com/doomemacs/core) configuration                                         |
| `.config/doom-legacy/` | Doom Emacs config for the pre-v3 install kept at `~/.config/emacs-legacy`                       |

## Getting Started

[mise](https://mise.jdx.dev/), `phora`, `henia` and `scrut` must be on your PATH.

```sh
git clone https://github.com/srnnkls/dotfiles.git ~/dotfiles
cd ~/dotfiles
cp phora.local.example.toml phora.local.toml   # keep the targets you want
phora sync --prune
```

A sync builds the pinned Tropos package with Henia, deploys the compiled Claude, Codex and Pi harnesses, links program configuration into the home directory, and runs `tests/scrut/tropos.md`. Advance Tropos with `phora update tropos --fast-forward --prune`.

For live Tropos development, override both sources in `phora.local.toml`:

```toml
[sources.tropos]
path = "~/projects/tropos"
deploy = "link"

[sources.tropos-fas]
path = "~/projects/tropos"
deploy = "link"
```

FAS rules then link into the working tree and take effect on save. Skills and harnesses remain copied Henia build output, so run `phora sync` after editing them.

## Structure

```
.
├── phora.toml                # Sources, the Henia build of Tropos, hooks
├── phora.local.example.toml  # Home destinations; copy to phora.local.toml
├── .claude/                  # Claude Code settings, hooks, commands, local skills
├── .config/                  # Program configuration, one directory per program
├── bin/                      # Scripts linked into ~/.local/bin
└── tests/                    # Scrut deployment checks and runner tests
```
