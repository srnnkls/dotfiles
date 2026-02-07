#!/usr/bin/env bash

set -euo pipefail

TROPOS_DIR="$HOME/projects/tropos"

# Install mise tools if missing
[[ -n "$(mise ls --missing -q 2>/dev/null)" ]] && mise install || true
[[ -n "$(mise ls --missing -q -C ~/.claude 2>/dev/null)" ]] && mise install -C ~/.claude || true

# Deploy tropos (skills/agents/commands) as real files (Claude Code's Glob tool doesn't follow symlinks)
for dir in skills agents commands; do
	rsync -a --delete "$TROPOS_DIR/$dir/" "$HOME/.claude/$dir/"
done

cupcake init --harness opencode
