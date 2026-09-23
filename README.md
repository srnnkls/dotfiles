# Dotfiles

Personal configuration files deployed with [phora](https://github.com/srnnkls/phora), together with the [Tropos](https://github.com/srnnkls/tropos) skills compiled by [henia](https://github.com/srnnkls/henia). See [Phora deployment](docs/phora.md) for how the tools divide the work.

## Contents

| Config          | Description                                                                                           |
|-----------------|-------------------------------------------------------------------------------------------------------|
| `.claude/`      | [Claude Code](https://docs.anthropic.com/en/docs/agents-and-tools/claude-code/overview) configuration |
| `.config/mise/` | [mise](https://mise.jdx.dev/) global tool versions                                                    |
| `.config/fas/`  | [fas](https://github.com/srnnkls/fas) configuration; rules come from Tropos                           |
| `.config/doom/` | [Doom Emacs](https://github.com/doomemacs/core) configuration                                         |
| `.config/doom-legacy/` | Doom Emacs config for the pre-v3 install kept at `~/.config/emacs-legacy`                       |
| `.tropos/`      | Prepared Tropos package with its pinned Loqui guidelines (generated, ignored)                         |
| `.henia/`       | Compiled Claude, Codex and Pi harnesses (generated, ignored)                                          |

## Getting Started

[mise](https://mise.jdx.dev/), `phora`, `henia` and `scrut` must be on your PATH.

```sh
git clone https://github.com/srnnkls/dotfiles.git ~/dotfiles
cd ~/dotfiles
cp phora.local.example.toml phora.local.toml   # keep the targets you want
phora sync --prune
```

A sync prepares the pinned Tropos package in `.tropos/`, compiles it into `.henia/`, links program configuration and the compiled harnesses into the home directory, and runs `tests/scrut/tropos.md`. Advance Tropos with `phora update tropos --fast-forward --prune`.

## Structure

```
.
├── phora.toml                # Sources, the Tropos prepare target, build hooks
├── phora.local.example.toml  # Home destinations; copy to phora.local.toml
├── .claude/                  # Claude Code settings, hooks, commands, local skills
├── .config/                  # Program configuration, one directory per program
├── bin/                      # Scripts linked into ~/.local/bin
├── docs/phora.md             # Deployment model and parity checks
└── tests/                    # Scrut deployment checks and runner tests
```
