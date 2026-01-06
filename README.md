# Dotfiles

Personal configuration files managed with [dotter](https://github.com/SuperCuber/dotter).

## Contents

| Config          | Description                                                                                           |
|-----------------|-------------------------------------------------------------------------------------------------------|
| `.claude/`      | [Claude Code](https://docs.anthropic.com/en/docs/agents-and-tools/claude-code/overview) configuration |
| `.config/mise/` | [mise](https://mise.jdx.dev/) global tool versions                                                    |
| `.cupcake/`     | [Cupcake](https://cupcake.eqtylab.io/) policy engine for Claude Code hooks                            |
| `.doom.d/`      | [Doom Emacs](https://github.com/doomemacs/doomemacs) configuration                                    |
| `.loqui/`       | [Loqui](https://github.com/srnnkls/loqui) language style guides (submodule)                           |

## Usage

### Prerequisites

[mise](https://mise.jdx.dev/) must be installed and available in your PATH.

### Clone

```sh
git clone https://github.com/srnnkls/dotfiles.git ~/dotfiles
```

### Deploy

```sh
cd ~/dotfiles
mise x ubi:SuperCuber/dotter -- dotter deploy
```

### Post-Deploy Hook

After deployment, dotter runs `.dotter/post_deploy.sh` which trusts and installs mise tools from:

1. `~/.config/mise/config.toml` (global tools)
2. `~/.claude/mise.toml` (Claude Code tools)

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
├── .cupcake/
│   ├── rulebook.yml     # Policy configuration
│   ├── policies/        # Rego policies for Claude Code hooks
│   ├── signals/         # Data providers for policies
│   └── tests/           # Policy tests
├── .doom.d/
│   ├── config.el
│   ├── init.el
│   ├── packages.el
│   ├── custom.el
│   ├── snippets/
│   └── themes/
├── .loqui/              # Git submodule
│   └── languages/       # Language style guides
└── .dotter/
    ├── global.toml    # Shared configuration
    ├── local.toml     # Machine-specific overrides
    └── post_deploy.sh # Runs after dotter deploy
```
