#!/usr/bin/env bash

set -euo pipefail

DOTFILES="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
TROPOS_CACHE="$DOTFILES/.cache/tropos"
TROPOS_REPO="https://github.com/srnnkls/tropos.git"
TROPOS_LOCAL="$HOME/projects/tropos"

mkdir -p "$(dirname "$TROPOS_CACHE")"

if [[ -d "$TROPOS_LOCAL" ]]; then
    if [[ ! -L "$TROPOS_CACHE" ]]; then
        rm -rf "$TROPOS_CACHE"
        ln -s "$TROPOS_LOCAL" "$TROPOS_CACHE"
    fi
elif [[ ! -d "$TROPOS_CACHE/.git" ]]; then
    git clone -q "$TROPOS_REPO" "$TROPOS_CACHE"
fi

# Loqui is an external reference: prefer the working checkout, otherwise use
# tropos's cache-backed clone. Link it before mounting the skill directories.
LOQUI_LOCAL="$HOME/projects/loqui"
mise trust "$TROPOS_CACHE/mise.toml" >/dev/null
if [[ -d "$LOQUI_LOCAL" ]]; then
    mise -C "$TROPOS_CACHE" run loqui-link --path "$LOQUI_LOCAL"
else
    mise -C "$TROPOS_CACHE" run loqui-link
fi

# Per-harness aliases so each dotter mapping has a unique source path.
alias_harness() {
    local dir="$DOTFILES/.cache/tropos-$1"
    mkdir -p "$dir"
    [[ -L "$dir/agents" ]] || ln -s ../tropos/agents "$dir/agents"
    [[ -L "$dir/skills" ]] || ln -s ../tropos/skills "$dir/skills"
}

alias_harness pi
alias_harness codex

alias_instruction() {
    local dir="$DOTFILES/.cache/tropos-$1"
    local source="../tropos/instructions/AGENTS.md"
    local link="$dir/AGENTS.md"
    mkdir -p "$dir"
    [[ -L "$link" && "$(readlink "$link")" == "$source" ]] && return
    if [[ -e "$link" || -L "$link" ]]; then
        printf 'error: %s does not resolve to %s\n' "$link" "$source" >&2
        exit 1
    fi
    ln -s "$source" "$link"
}

alias_instruction claude
alias_instruction opencode
alias_instruction pi

# Codex enumerates direct children of ~/.codex/skills/ (alongside bundled
# .system/), and its loader doesn't traverse per-file symlinks. Materialize
# each tropos skill as a directory-level symlink so codex sees real dirs.
codex_skills="$HOME/.codex/skills"
mkdir -p "$codex_skills"
for skill in "$TROPOS_CACHE/skills"/*/; do
    [[ -d "$skill" ]] || continue
    name="$(basename "$skill")"
    [[ "$name" == ".system" ]] && continue
    link="$codex_skills/$name"
    [[ -L "$link" ]] && continue
    ln -s "$skill" "$link"
done
