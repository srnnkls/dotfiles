#!/usr/bin/env bash

set -euo pipefail

DOTFILES="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
TROPOS_CACHE="$DOTFILES/.cache/tropos"

# Install mise tools if missing
[[ -n "$(mise ls --missing -q 2>/dev/null)" ]] && mise install || true
[[ -n "$(mise ls --missing -q -C ~/.claude 2>/dev/null)" ]] && mise install -C ~/.claude || true

# Deploy tropos
tropos_src="$(mise set TROPOS_DIR 2>/dev/null)" || true
if [[ -z "$tropos_src" ]]; then
    git -C "$TROPOS_CACHE" pull -q 2>/dev/null || git clone -q "https://github.com/srnnkls/tropos.git" "$TROPOS_CACHE"
    tropos_src="$TROPOS_CACHE"
fi
for dir in skills agents commands; do
    target="$HOME/.claude/$dir"
    if [[ -L "$target" ]]; then
        continue
    elif [[ -e "$target" ]]; then
        echo "SKIP: $target already exists" >&2
        continue
    fi
    ln -s "$tropos_src/$dir" "$target"
done
