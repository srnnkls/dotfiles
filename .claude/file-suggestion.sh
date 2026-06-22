#!/usr/bin/env bash
# CC's @-picker drops symlinks (--follow restores them) and lists our stdout verbatim (no fuzzy pass), so we filter here.

raw="$(cat)"
cwd="$(printf '%s' "$raw" | jq -r '.cwd // ""')"
query="$(printf '%s' "$raw" | jq -r '.query // ""')"
rawquery="$query"
# rg --files paths are repo-relative; fold ~/ , cwd, and ./ off the query so @~/repo/path still matches.
query="${query/#\~\//$HOME/}"
[ -n "$cwd" ] && query="${query#"$cwd"/}"
query="${query#./}"
# CC keeps only suggestions that begin with the exact path the user typed.
prefix="${rawquery%"$query"}"

prune=(.git node_modules target .venv __pycache__ .mypy_cache .pytest_cache .cache dist build .next .turbo)
globs=()
for d in "${prune[@]}"; do globs+=(--glob "!**/$d/**"); done

softprune=(.worktrees)
min_unprune_prefix=2
IFS='/' read -ra segs <<<"$query"
for d in "${softprune[@]}"; do
  hit=0
  for seg in "${segs[@]}"; do
    [ "${#seg}" -ge "$min_unprune_prefix" ] && case "$d" in "$seg"*) hit=1; break ;; esac
  done
  [ "$hit" -eq 0 ] && globs+=(--glob "!**/$d/**")
done

# sig folds the prune set in, else un-pruned (.worktrees) keystrokes would reuse the pruned cache.
sig="$(printf '%s\0' "$PWD" "${globs[@]}" | cksum | cut -d' ' -f1)"
cache="${TMPDIR:-/tmp}/cc-fsugg-$sig"
now="$(date +%s)"
mtime="$(stat -f %m "$cache" 2>/dev/null || echo 0)"
if [ "$((now - mtime))" -lt 3 ]; then
  files="$(cat "$cache")"
else
  # --no-ignore-vcs mirrors settings.json respectGitignore:false (vendored resources/, scopes/ stay searchable); sort -u makes rg's parallel order deterministic.
  files="$(rg --files --hidden --follow --no-ignore-vcs "${globs[@]}" 2>/dev/null | LC_ALL=C sort -u)"
  printf '%s\n' "$files" > "$cache.$$" && mv -f "$cache.$$" "$cache"  # atomic: overlapping invocations never read a partial cache
fi

# No pipefail: a SIGPIPE from head must not fail the script, or CC drops every result.
if [ -z "$query" ]; then
  printf '%s\n' "$files" | head -n 200 | awk -v p="$prefix" '{print p $0}'
else
  printf '%s\n' "$files" | fzf --filter="$query" | head -n 200 | awk -v p="$prefix" '{print p $0}'
fi
