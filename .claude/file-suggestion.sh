#!/usr/bin/env bash
# CC's @-picker drops symlinks (--follow restores them) and lists our stdout verbatim (no fuzzy pass), so we filter here.

raw="$(cat)"
cwd="$(printf '%s' "$raw" | jq -r '.cwd // ""')"
query="$(printf '%s' "$raw" | jq -r '.query // ""')"
# rg --files paths are repo-relative; fold ~/ , cwd, and ./ off the query so @~/repo/path still matches.
query="${query/#\~\//$HOME/}"
[ -n "$cwd" ] && query="${query#"$cwd"/}"
query="${query#./}"
prune=(.git .worktrees node_modules target .venv __pycache__ .mypy_cache .pytest_cache dist build .next .turbo)
globs=(); for d in "${prune[@]}"; do globs+=(--glob "!**/$d/**"); done
# --no-ignore-vcs mirrors settings.json respectGitignore:false (vendored resources/, scopes/ stay searchable); sort -u makes rg's parallel order deterministic.
files="$(rg --files --hidden --follow --no-ignore-vcs "${globs[@]}" 2>/dev/null | LC_ALL=C sort -u)"

# No pipefail: a SIGPIPE from head must not fail the script, or CC drops every result.
if [ -z "$query" ]; then
  printf '%s\n' "$files" | head -n 200
else
  printf '%s\n' "$files" | fzf --filter="$query" | head -n 200
fi
