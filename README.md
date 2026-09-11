# Dotfiles

Personal configuration files managed with [dotter](https://github.com/SuperCuber/dotter).

## Contents

| Config          | Description                                                                                           |
|-----------------|-------------------------------------------------------------------------------------------------------|
| `.claude/`      | [Claude Code](https://docs.anthropic.com/en/docs/agents-and-tools/claude-code/overview) configuration |
| `.config/mise/` | [mise](https://mise.jdx.dev/) global tool versions                                                    |
| `.config/fas/`  | [fas](https://github.com/srnnkls/fas) rule engine for agent hooks                                     |
| `.config/doom/` | [Doom Emacs](https://github.com/doomemacs/core) configuration                                         |
| `.config/doom-legacy/` | Doom Emacs config for the pre-v3 install kept at `~/.config/emacs-legacy`                       |
| `.cache/tropos/skills/loqui/reference/loqui` | [Loqui](https://github.com/srnnkls/loqui) language guidelines linked to a checkout |
| `.opencode/`    | [OpenCode](https://github.com/anomalyco/opencode) configuration                                       |

## Getting Started

### Prerequisites

[mise](https://mise.jdx.dev/) must be installed and available in your PATH.

### Clone

```sh
git clone https://github.com/srnnkls/dotfiles.git ~/dotfiles
cd ~/dotfiles

```

### Configure
Dotter requires a local configuration file `.dotter/local.toml` (gitignored) to specify which packages to deploy. Create this file:

```sh
cat > .dotter/local.toml << 'EOF'
packages = ["claude", "doom", "fas", "mise", "opencode", "tropos", "zsh"] # Add or remove packages as desired
EOF
```

### Deploy

```sh
.dotter/pre_deploy.sh
mise x ubi:SuperCuber/dotter -- dotter deploy
.dotter/post_deploy.sh
```

The pre-deploy script uses `~/projects/tropos` when available, otherwise cloning tropos into `.cache/tropos`, and creates Dotter's unique source aliases. It also runs tropos's `loqui-link` task: `~/projects/loqui` is preferred, with a cache-backed clone as the fallback. This makes the language guides available through the deployed `$loqui` skill, including Emacs Lisp and Zig.

The declarative `tropos` package mounts agent definitions, skills, and canonical global instructions for the configured harnesses. The pre-deploy hook creates directory links for Codex skills alongside its bundled `.system` skills. Tropos owns the instruction source at `instructions/AGENTS.md`; Dotter links it into each harness.

## Structure

```
.
├── .claude/
│   ├── settings.json
│   ├── mise.toml      # Claude Code tool dependencies
│   ├── agents/        # Custom subagent definitions
│   ├── commands/      # Slash commands (plan, code, pr)
│   ├── hooks/         # Event hooks (validation, formatting)
│   └── skills/        # Reusable skill prompts
├── .config/
│   ├── mise/
│   │   └── config.toml  # Global tool versions
│   ├── fas/
│   │   └── rules/       # CUE rules for agent hooks
│   ├── doom/            # Doom Emacs (v3)
│   │   ├── config.el
│   │   ├── init.el
│   │   ├── packages.el
│   │   ├── custom.el
│   │   ├── snippets/
│   │   └── themes/
│   └── doom-legacy/     # pre-v3 Doom config
├── .cache/
│   └── tropos/          # Local checkout link or cached clone
│       └── skills/loqui/reference/loqui/  # Linked language guidelines
├── .opencode/
│   └── opencode.json    # Provider/model configuration
└── .dotter/
    ├── global.toml    # Shared configuration
    ├── local.toml     # Machine-specific overrides
    └── post_deploy.sh # Runs after dotter deploy
```
