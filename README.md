# Dotfiles

Personal configuration files deployed with [phora](https://github.com/srnnkls/phora), together with the [Tropos](https://github.com/srnnkls/tropos) skills compiled by [henia](https://github.com/srnnkls/henia).

Each program has one directory at the top level. `phora.toml` declares the sources and `phora.local.toml` their destinations: the `config` source goes to `~/.config`, `doom/` to `~/.config/doom`, `claude/` to `~/.claude`, `zsh/` to `~`.

## Setup

On a new Mac:

```sh
curl -fsSL https://raw.githubusercontent.com/srnnkls/dotfiles/main/bin/bootstrap | bash
```

`bin/bootstrap` installs Homebrew with the Command Line Tools, logs `gh` in, clones this repository to `~/dotfiles`, installs mise and runs `mise bootstrap`.

`mise bootstrap` applies the `[bootstrap]` tables of `mise/config.toml`: Homebrew packages, LaunchAgents, macOS preferences and the mise tools. Its `bootstrap` task then deploys with phora and Henia, installs `hc` and `gh-watch`, builds Emacs and installs Doom. Rerun it at any time; `mise bootstrap status` shows what differs.

App Store apps need `mise bootstrap -E appstore`. Sign in to the App Store first, because `mas` hangs when signed out. It asks for your macOS password.

`tests/vm/run HOST` tests the bootstrap of the committed HEAD in a fresh macOS VM on HOST, a Mac reachable over ssh. The first run asks for HOST's sudo password and builds the VM template from `tests/vm/tahoe.pkr.hcl`; `tests/vm/mise.toml` declares what HOST needs.

### Machine-local state

Git ignores these files. Copy the ones you want from another machine into `~/dotfiles`, or write them anew, then rerun `mise bootstrap`:

| File | Holds |
|------|-------|
| `phora.local.toml` | Deployment targets and local source overrides; bootstrap creates it from `phora.local.example.toml` |
| `mise/config.local.toml` | Machine environment (`TROPOS_DIR`, `GOG_ACCOUNT`), trusted config paths, extra tools |
| `git/config.local` | Git identity (`user.email`) |
| `doom/config.local.el` | Personal Doom settings such as the org-gcal calendar |
| `doom/packages.local.el` | Doom packages built from `~/projects` checkouts; clone those first |
| `claude/settings.local.json` | Claude Code permission allowlist |
| `resources/` | Reference material and links into `~/projects` |

Secrets live in 1Password: sign in to the app and enable its CLI integration. fnox caches the proxy's secrets, encrypted with an age key that each machine generates for itself; [`claude-code-proxy/README.md`](claude-code-proxy/README.md#credentials) has the commands.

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
