# Dotfiles

Personal configuration files managed with [dotter](https://github.com/SuperCuber/dotter).

## Contents

| Config          | Description                                                                                           |
|-----------------|-------------------------------------------------------------------------------------------------------|
| `.claude/`      | [Claude Code](https://docs.anthropic.com/en/docs/agents-and-tools/claude-code/overview) configuration |
| `.config/mise/` | [mise](https://mise.jdx.dev/) global tool versions                                                    |
| `.doom.d/`      | [Doom Emacs](https://github.com/doomemacs/doomemacs) configuration                                    |

## Usage

### Prerequisites

[mise](https://mise.jdx.dev/) must be installed and available in your PATH.

### Deploy

```sh
cd ~/dotfiles
mise x ubi:SuperCuber/dotter -- dotter deploy
```

### Post-Deploy Hook

After deployment, dotter automatically runs `.dotter/post_deploy.sh` which:

1. Trusts and installs global mise tools (dotter, gh, node, rust, etc.)
2. Trusts and installs Claude Code dependencies (uv, dignity)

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
│   └── mise/
│       └── config.toml  # Global tool versions
├── .doom.d/
│   ├── config.el
│   ├── init.el
│   ├── packages.el
│   ├── custom.el
│   ├── snippets/
│   └── themes/
└── .dotter/
    ├── global.toml    # Shared configuration
    ├── local.toml     # Machine-specific overrides
    └── post_deploy.sh # Runs after dotter deploy
```
