# Dotfiles

Personal configuration files deployed with [phora](https://github.com/srnnkls/phora), together with the [Tropos](https://github.com/srnnkls/tropos) skills compiled by [henia](https://github.com/srnnkls/henia).

## Contents

| Config          | Description                                                                                           |
|-----------------|-------------------------------------------------------------------------------------------------------|
| `.claude/`      | [Claude Code](https://docs.anthropic.com/en/docs/agents-and-tools/claude-code/overview) configuration |
| `.config/mise/` | [mise](https://mise.jdx.dev/) global tool versions                                                    |
| `.config/fas/`  | [fas](https://github.com/srnnkls/fas) configuration; rules come from Tropos                           |
| `.config/doom/` | [Doom Emacs](https://github.com/doomemacs/core) configuration                                         |

## Getting Started

`bootstrap` sets up a Mac from nothing: the Command Line Tools, Homebrew and the Brewfile, `gh` and its login, this checkout in `~/dotfiles`, the mise tools, the phora deployment, the Henia harnesses, Emacs and Doom. It runs from a checkout as `./bootstrap` or piped:

```sh
curl -fsSL https://raw.githubusercontent.com/srnnkls/dotfiles/main/bootstrap | bash
```

Every step converges, so a rerun only does what is missing. App Store apps wait for an App Store sign-in; run `brew bundle --file ~/dotfiles/.config/homebrew/Brewfile` afterwards.

A phora sync deploys program configuration, builds the pinned Tropos package with Henia, deploys the compiled Claude, Codex and Pi harnesses, and runs `tests/scrut/tropos.md`. Advance Tropos with `phora update tropos --prune`.

### Machine-local state

The checkout ignores these files, so a new machine gets them from the old one. Copy them into `~/dotfiles`, then rerun `./bootstrap`:

| File | Holds |
|------|-------|
| `phora.local.toml` | Deployment targets and local source overrides; without it, bootstrap copies `phora.local.example.toml` |
| `.config/mise/config.local.toml` | Machine environment (`FNOX_AGE_KEY`, `TROPOS_DIR`, `GOG_ACCOUNT`), trusted config paths, extra tools |
| `.config/git/config.local` | Git identity (`user.email`) |
| `.config/doom/config.local.el` | Personal Doom settings such as the org-gcal calendar |
| `.config/doom/packages.local.el` | Doom packages loaded from `~/projects` checkouts, which must exist before the Doom sync |
| `.claude/settings.local.json` | Claude Code permission allowlist |
| `resources/` | Reference material and links into `~/projects` |

fnox decrypts its `age-local` secrets with the age identity in the login Keychain item `fnox-age-key`, among them the claude-code-proxy snapshot in `~/.config/claude-code-proxy/fnox.local.toml`. Read it on the old machine and store it on the new one, which prompts for the value:

```sh
security find-generic-password -s fnox-age-key -w
security add-generic-password -s fnox-age-key -a "$USER" -w
```

Secrets from the `getml-onepass` provider need the 1Password app signed in with its CLI integration enabled. `.config/claude-code-proxy/README.md` recreates the proxy snapshot.

### Live Tropos development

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
├── bootstrap                 # New-machine setup, from a checkout or piped
├── hk.pkl                    # Pre-commit secret scan
├── phora.toml                # Sources, the Henia build of Tropos, hooks
├── phora.local.example.toml  # Home destinations; copy to phora.local.toml
├── .claude/                  # Claude Code settings, hooks, commands, local skills
├── .config/                  # Program configuration, one directory per program
├── bin/                      # Scripts linked into ~/.local/bin
└── tests/                    # Scrut deployment checks and runner tests
```
