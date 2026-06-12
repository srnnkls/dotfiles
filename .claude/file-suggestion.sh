#!/usr/bin/env bash
# CC's @-picker skips symlinks; --follow restores them. CC pipes {query,...} on
# stdin and lists our stdout verbatim (no fuzzy pass of its own), so we filter.

# Strip a leading ./ : rg --files emits no such prefix, so it only breaks fuzzy matching.
query="$(jq -r '.query // ""' | sed 's#^\./##')"
# --sort path: rg's parallel traversal is otherwise non-deterministic, so fzf's input-order tie-break shuffles equal-scored files across the head cap.
files="$(rg --files --hidden --follow --sort path --glob '!.git/*' 2>/dev/null)"

# No pipefail: a SIGPIPE from head must not fail the script, or CC drops every result.
if [ -z "$query" ]; then
  printf '%s\n' "$files" | head -n 200
else
  printf '%s\n' "$files" | fzf --filter="$query" | head -n 200
fi
