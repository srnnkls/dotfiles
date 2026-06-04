#!/usr/bin/env bash
# CC's @-picker skips symlinks; --follow restores them. CC pipes {query,...} on
# stdin and lists our stdout verbatim (no fuzzy pass of its own), so we filter.

query="$(jq -r '.query // ""')"
files="$(rg --files --hidden --follow --glob '!.git/*' 2>/dev/null)"

# No pipefail: a SIGPIPE from head must not fail the script, or CC drops every result.
if [ -z "$query" ]; then
  printf '%s\n' "$files" | head -n 200
else
  printf '%s\n' "$files" | fzf --filter="$query" | head -n 200
fi
