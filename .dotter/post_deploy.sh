#!/usr/bin/env bash

set -euo pipefail

# Install mise tools if missing
[[ -n "$(mise ls --missing -q 2>/dev/null)" ]] && mise install || true
[[ -n "$(mise ls --missing -q -C ~/.claude 2>/dev/null)" ]] && mise install -C ~/.claude || true

# Install tropos skill helpers (peer, issue) onto PATH via their mise tasks
DOTFILES="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
TROPOS="$DOTFILES/.cache/tropos"
if [[ -f "$TROPOS/mise.toml" ]]; then
    mise trust "$TROPOS/mise.toml" >/dev/null 2>&1 || true
    TROPOS_ROOT="$(git -C "$TROPOS" rev-parse --show-toplevel 2>/dev/null || echo "$TROPOS")"
    for tool in peer issue; do
        src="$TROPOS_ROOT/skills/$tool/scripts/$tool"
        dest="$HOME/.local/bin/$tool"
        [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]] && continue
        mise -C "$TROPOS" run "install-$tool" || true
    done
fi
