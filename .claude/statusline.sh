#!/usr/bin/env bash
set -euo pipefail

readonly BRANCH_WIDTH=39

input=$(cat)

IFS=$'\t' read -r model dir used size pct < <(jq -r '[
  .model.display_name,
  .workspace.current_dir,
  (.context_window.total_input_tokens // 0),
  (.context_window.context_window_size // 200000),
  ((.context_window.used_percentage // 0) | floor)
] | @tsv' <<<"$input")

common=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
if [[ -n $common ]]; then
  root=$(basename "$(dirname "$common")")
else
  root=$(basename "$dir")
fi

branch=$(git -C "$dir" branch --show-current 2>/dev/null || true)
if ((${#branch} > BRANCH_WIDTH)); then
  branch="${branch:0:BRANCH_WIDTH-1}…"
fi

human() {
  awk -v n="$1" 'BEGIN {
    if (n >= 1000000) printf "%.1fM", n / 1000000
    else if (n >= 1000) printf "%.0fk", n / 1000
    else printf "%d", n
  }'
}

printf '%s | %s' "$model" "$root"
[[ -n $branch ]] && printf ' | %s' "$branch"
printf ' | %s/%s (%s%%)\n' "$(human "$used")" "$(human "$size")" "$pct"
