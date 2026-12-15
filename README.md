# Dotfiles

Personal configuration files deployed with [phora](https://github.com/srnnkls/phora), together with the [Tropos](https://github.com/srnnkls/tropos) skills compiled by [henia](https://github.com/srnnkls/henia).

Each program has one directory at the top level. `phora.toml` declares the sources and `phora.local.toml` their destinations: the `config` source goes to `~/.config`, `doom/` to `~/.config/doom`, `claude/` to `~/.claude`, `zsh/` to `~`.

## Getting Started

`bin/bootstrap` sets up a Mac from nothing: Homebrew with the Command Line Tools, `gh` and its login, this checkout in `~/dotfiles`, and mise, which then runs `mise bootstrap`. On a new machine, pipe it:

```sh
curl -fsSL https://raw.githubusercontent.com/srnnkls/dotfiles/main/bin/bootstrap | bash
```

`mise bootstrap` converges the rest from `mise/config.toml`, whose `[bootstrap]` tables declare the machine: Homebrew formulae and casks, App Store apps, LaunchAgents, macOS preferences and the mise tools. Its `bootstrap` task then runs the phora deployment, the Henia harnesses, Emacs and Doom. Rerun `mise bootstrap` at any time; it only changes what differs, and `mise bootstrap status` shows the drift.

App Store apps install only with `mise bootstrap -E appstore`. Sign in to the App Store app first: `mas` needs a signed-in Apple Account and cannot sign in itself, and signed out it hangs instead of failing. It also asks for your macOS password, since installing needs root.

`tests/vm/run HOST` tests the piped bootstrap of the committed HEAD in a fresh macOS VM on HOST, any Mac reachable over ssh. It first converges HOST to `tests/vm/mise.toml` with `mise bootstrap remote`: [tart](https://tart.run), Packer, the VM key, and Local Network access to the VM bridge, which needs HOST's sudo password the first time. It builds the VM template from `tests/vm/tahoe.pkr.hcl` on first use.

### Machine-local state

The checkout ignores these files, so a new machine takes them from the old one. Copy them into `~/dotfiles`, then rerun `mise bootstrap`:

| File | Holds |
|------|-------|
| `phora.local.toml` | Deployment targets and local source overrides; without it, bootstrap copies `phora.local.example.toml` |
| `mise/config.local.toml` | Machine environment (`TROPOS_DIR`, `GOG_ACCOUNT`), trusted config paths, extra tools |
| `git/config.local` | Git identity (`user.email`) |
| `doom/config.local.el` | Personal Doom settings such as the org-gcal calendar |
| `doom/packages.local.el` | Doom packages loaded from `~/projects` checkouts, which must exist before the Doom sync |
| `claude/settings.local.json` | Claude Code permission allowlist |
| `resources/` | Reference material and links into `~/projects` |

fnox decrypts its `age-local` secrets, the claude-code-proxy snapshot among them, with the age identity in the login Keychain item `fnox-age-key`. Read it on the old machine and store it on the new one, which prompts for the value:

```sh
security find-generic-password -s fnox-age-key -w
security add-generic-password -s fnox-age-key -a "$USER" -w
```

Secrets from the `getml-onepass` provider need the 1Password app signed in with its CLI integration enabled; `claude-code-proxy/README.md` recreates the proxy snapshot.

## Tropos

phora deploys two parts of the pinned Tropos package: its FAS rules into `~/.config/fas/rules`, and the `peer` and `issue` scripts into `~/.local/bin`. Advance the pin with `phora update tropos --prune`. The skills and the Claude and Codex harnesses come from `henia sync --global`, which the `bootstrap` mise task runs after the phora sync; `henia/config.toml` declares that build's Tropos dependency.

To work on Tropos live, override the source in `phora.local.toml`:

```toml
[sources.tropos]
path = "~/projects/tropos"
deploy = "link"
```

FAS rules and scripts then link into the working tree and take effect on save. Henia reads the same checkout when `~/.config/henia/config.local.toml` sets `[dependencies.tropos]` to `path = "~/projects/tropos"`; its skills and harnesses stay copied build output, so run `henia sync --global` after editing them.

## Scripts

phora links these from `bin/` into `~/.local/bin`:

| Script | Does |
|--------|------|
| `e` | Opens files in the Emacs server, starting Emacs when none answers; `--phone` uses the phone layout, `--gui` a GUI frame |
| `emacs-server-up` | Starts Emacs.app unless an Emacs server answers |
| `emacsclient-server-edit` | Runs `emacsclient` after recording the frontmost app and window layout for the edit to return to |
| `ghostty-mode` | Switches whether Ghostty or Emacs owns the super key |
| `ghostty-new-tab` | Opens a Ghostty tab in the directory of the focused Herdr pane |
| `herdr-focused-cwd` | Prints the working directory of the Herdr pane focused in the session a terminal title names |
| `restore-app-icons` | Replaces app icons with the PNGs in `~/.config/app-icons` |

## Wrappers

phora links these from `wrappers/` into `~/.local/wrappers`, which `.zprofile` puts ahead of the programs they wrap; each runs the next program of its name on `PATH`:

| Wrapper | Does |
|---------|------|
| `gh` | With git config `gh-merge.requireGreen` true, `gh pr merge` merges only when CI is green; otherwise it passes through |
| `hc` | Stashes a half-written prompt before `send` |

## Structure

```
.
├── phora.toml                # Sources and sync hooks
├── phora.local.example.toml  # Home destinations; copy to phora.local.toml
├── hk.pkl                    # Pre-commit secret scan
├── apps/                     # Overrides merged into installed apps, such as Emacs.app's document types
├── <program>/                # One directory per program: claude/, doom/, mise/, zsh/, …
├── bin/                      # Scripts linked into ~/.local/bin, and the bootstrap entrypoint
├── wrappers/                 # Wrappers linked into ~/.local/wrappers, ahead of the programs they wrap
└── tests/                    # Scrut deployment checks, runner tests, and the bootstrap VM test
```
