#!/usr/bin/env bash
# Claude Code prints this command's stdout verbatim, so filtering happens here.
# Candidates follow limen's `@' completion in Emacs: a project's files as
# project.el lists them, or a path once it is written from `~', `/' or `.';
# every space-separated part of the query is a substring or a regexp,
# case-insensitive while it is lower case, and matches sort shortest first.

set -u

limit=200

if [ "$#" -gt 0 ]; then
  query="$1"
else
  command -v jq >/dev/null 2>&1 || exit 0
  query="$(jq -r 'if type == "object" and ((.query // "") | type == "string") then (.query // "") else empty end' 2>/dev/null)" || exit 0
fi

root="$PWD"

matching() {
  local part patterns="" words status
  read -r -a words <<<"$1"
  for part in "${words[@]+"${words[@]}"}"; do
    { [[ "" =~ $part ]]; } 2>/dev/null
    status=$?
    patterns+="$((status < 2)) "
  done
  QUERY="$1" PATTERNS="$patterns" awk '
    BEGIN {
      count = split(ENVIRON["QUERY"], parts, " ")
      split(ENVIRON["PATTERNS"], pattern, " ")
      for (i = 1; i <= count; i++) folded[i] = parts[i] == tolower(parts[i])
    }
    {
      for (i = 1; i <= count; i++) {
        text = folded[i] ? tolower($0) : $0
        if (!index(text, parts[i]) && !(pattern[i] && text ~ parts[i])) next
      }
      print length($0) "\t" $0
    }
  ' | LC_ALL=C sort -t "$(printf '\t')" -k1,1n -k2 | cut -f2- | head -n "$limit"
}

paths() {
  local written="$1" directory name entry
  case "$written" in
    \~) written="$HOME/" ;;
    \~/*) written="$HOME/${written#\~/}" ;;
  esac
  case "$written" in /*) ;; *) written="$root/$written" ;; esac
  directory="${written%/*}/"
  name="${written##*/}"
  directory="$(cd "$directory" 2>/dev/null && pwd)" || return
  directory="${directory%/}/"
  shopt -s dotglob nullglob
  for entry in "$directory"*; do
    if [ -d "$entry" ]; then
      printf '%s/\n' "${entry##*/}"
    else
      printf '%s\n' "${entry##*/}"
    fi
  done | matching "$name" | while IFS= read -r entry; do
    printf '%s%s\n' "$directory" "$entry"
  done
}

files() {
  git ls-files -z --cached --others --exclude-standard 2>/dev/null |
    tr '\0' '\n' | LC_ALL=C sort -u
}

case "$query" in
  \~ | \~/* | /* | .*) paths "$query" ;;
  *)
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      files | matching "$query"
    else
      paths "$query"
    fi
    ;;
esac
