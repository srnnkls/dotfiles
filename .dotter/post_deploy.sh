#!/usr/bin/env bash

set -euo pipefail

DOTFILES="{{dotter.current_dir}}"
LOQUI_DEPLOY_SOURCE_DIR="$DOTFILES/.loqui"
CODE_IMPLEMENT_SKILL_TARGET_DIR="$HOME/.claude/skills/code-implement"
LOQUI_DEPLOY_TARGET_DIR="$CODE_IMPLEMENT_SKILL_TARGET_DIR/resources/loqui"
OPENCODE_DEPLOY_TARGET_DIR="$HOME/.config/opencode"

# Install mise tools if missing
[[ -n "$(mise ls --missing -q 2>/dev/null)" ]] && mise install || true
[[ -n "$(mise ls --missing -q -C ~/.claude 2>/dev/null)" ]] && mise install -C ~/.claude || true

# Init loqui (language guidelines) as submodule
git -C "$DOTFILES" submodule update --init --recursive $LOQUI_DEPLOY_SOURCE_DIR 2>/dev/null || true

# Deploy loqui as real files (Claude Code's Glob tool doesn't follow symlinks)
mkdir -p "$LOQUI_DEPLOY_TARGET_DIR"
rsync -a --delete "$LOQUI_DEPLOY_SOURCE_DIR/" "$LOQUI_DEPLOY_TARGET_DIR"

# Sync CLAUDE.md to OpenCode AGENTS.md
rsync -aL "$DOTFILES/.shared/AGENTS.md" "$OPENCODE_DEPLOY_TARGET_DIR/AGENTS.md" && mise x -- openskills sync -y -o "$OPENCODE_DEPLOY_TARGET_DIR/AGENTS.md" >/dev/null
