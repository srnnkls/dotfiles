# Dotfiles

Personal configuration files managed with [dotter](https://github.com/SuperCuber/dotter).

## Contents

| Config | Description |
|--------|-------------|
| `.claude/` | [Claude Code](https://docs.anthropic.com/en/docs/agents-and-tools/claude-code/overview) configuration |
| `.doom.d/` | [Doom Emacs](https://github.com/doomemacs/doomemacs) configuration |

## Usage

### Prerequisites

[mise](https://mise.jdx.dev/) must be installed and available in your PATH.

Install dotter:

```sh
mise use -g ubi:SuperCuber/dotter
```

### Deploy

```sh
cd ~/dotfiles
dotter deploy
```

### Post-Deploy Hook

After deployment, dotter automatically runs `.dotter/post_deploy.sh` which:

1. Trusts the Claude Code mise configuration
2. Installs Claude Code dependencies (uv, dignity)

This ensures tools required by Claude Code hooks and commands are available.

## Structure

```
.
├── .claude/
│   ├── settings.json
│   ├── agents/        # Custom subagent definitions
│   ├── commands/      # Slash commands (plan, code, pr)
│   ├── hooks/         # Event hooks (validation, formatting)
│   └── skills/        # Reusable skill prompts
├── .doom.d/
│   ├── config.el
│   ├── init.el
│   ├── packages.el
│   ├── custom.el
│   ├── snippets/
│   └── themes/
└── .dotter/
    ├── global.toml    # Shared configuration
    └── local.toml     # Machine-specific overrides
```
