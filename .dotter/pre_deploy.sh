#!/usr/bin/env bash

set -euo pipefail

DOTFILES="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
TROPOS_CACHE="$DOTFILES/.cache/tropos"
TROPOS_REPO="https://github.com/srnnkls/tropos.git"

mkdir -p "$(dirname "$TROPOS_CACHE")"

if [[ ! -d "$TROPOS_CACHE/.git" ]]; then
    git clone -q "$TROPOS_REPO" "$TROPOS_CACHE"
fi
