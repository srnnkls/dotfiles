# Dotfiles

Personal configuration files managed with [dotter](https://github.com/SuperCuber/dotter).

## Contents

| Config          | Description                                                                                           |
|-----------------|-------------------------------------------------------------------------------------------------------|
| `.claude/`      | [Claude Code](https://docs.anthropic.com/en/docs/agents-and-tools/claude-code/overview) configuration |
| `.config/mise/` | [mise](https://mise.jdx.dev/) global tool versions                                                    |
| `.config/fas/`  | [fas](https://github.com/srnnkls/fas) rule engine for agent hooks                                     |
| `.doom.d/`      | [Doom Emacs](https://github.com/doomemacs/doomemacs) configuration                                    |
| `.loqui/`       | [Loqui](https://github.com/srnnkls/loqui) language style guides (submodule)                           |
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
packages = ["claude", "doom", "fas", "mise", "opencode", "zsh"] # Add or remove packages as desired
EOF
```

### Deploy

```sh
mise x ubi:SuperCuber/dotter -- dotter deploy
```

Dotter runs `.dotter/pre_deploy.sh` before deploying so it can clone the tropos repository into `.cache/tropos` if it is missing; after that the declarative `tropos` package in `.dotter/global.toml` mounts the Claude and Pi skill links.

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
│   └── fas/
│       └── rules/       # CUE rules for agent hooks
├── .doom.d/
│   ├── config.el
│   ├── init.el
│   ├── packages.el
│   ├── custom.el
│   ├── snippets/
│   └── themes/
├── .loqui/              # Git submodule
│   └── languages/       # Language style guides
├── .opencode/
│   ├── AGENTS.md        # Agent instructions
│   └── opencode.json    # Provider/model configuration
└── .dotter/
    ├── global.toml    # Shared configuration
    ├── local.toml     # Machine-specific overrides
    └── post_deploy.sh # Runs after dotter deploy
```
