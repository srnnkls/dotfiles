#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(dirname "${BASH_SOURCE[0]}")/.."

[[ -n "$(mise ls --missing -q)" ]] && mise install || true
[[ -n "$(mise ls --missing -q -C ~/.claude)" ]] && mise install -C ~/.claude || true

# Init loqui submodule if not already initialized
if git -C "$DOTFILES_DIR" submodule status .loqui | grep -q '^-'; then
    git -C "$DOTFILES_DIR" submodule update --init .loqui
fi

# Symlink languages to loqui (only if directory is empty)
LANGUAGES_DIR="$DOTFILES_DIR/.claude/skills/code-implement/resources/languages"
if [[ -z "$(ls -A "$LANGUAGES_DIR" 2>/dev/null)" ]]; then
    for lang in "$DOTFILES_DIR/.loqui/languages"/*; do
        name=$(basename "$lang")
        target="$LANGUAGES_DIR/$name"
        if [[ -e "$target" ]]; then
            echo "Error: $target already exists" >&2
            exit 1
        fi
        ln -s "$lang" "$target"
    done
fi
