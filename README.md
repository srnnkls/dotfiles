# Dotfiles

Personal configuration files managed with [dotter](https://github.com/SuperCuber/dotter).

## Contents

| Config | Description |
|--------|-------------|
| `.claude/` | [Claude Code](https://docs.anthropic.com/en/docs/agents-and-tools/claude-code/overview) configuration |
| `.config/karabiner/` | [Karabiner-Elements](https://karabiner-elements.pqrs.org/) keyboard customization |
| `.config/iterm2/` | iTerm2 settings |
| `.doom.d/` | [Doom Emacs](https://github.com/doomemacs/doomemacs) configuration |
| `.zshrc` | Zsh shell configuration |

## Usage

### Prerequisites

Install dotter:

```sh
mise use -g ubi:SuperCuber/dotter
```

### Deploy

```sh
cd ~/dotfiles
dotter deploy
```

## Structure

```
.
├── .claude/
│   ├── settings.json
│   ├── agents/        # Custom subagent definitions
│   ├── commands/      # Slash commands (plan, code, pr)
│   ├── hooks/         # Event hooks (validation, formatting)
│   └── skills/        # Reusable skill prompts
├── .config/
│   ├── iterm2/
│   └── karabiner/
├── .doom.d/
│   ├── config.el
│   ├── init.el
│   ├── packages.el
│   ├── custom.el
│   ├── snippets/
│   └── themes/
├── .dotter/
│   ├── global.toml    # Shared configuration
│   └── local.toml     # Machine-specific overrides
└── .zshrc
```
