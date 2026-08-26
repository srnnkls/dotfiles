#!/usr/bin/env zsh

set -eu

readonly repository=${0:A:h:h}
readonly temporary_directory=$(mktemp -d)
trap 'command rm -rf -- "$temporary_directory"' EXIT

mkdir -p "$temporary_directory/bin"
print -r -- '#!/bin/sh
exit 0' >"$temporary_directory/bin/git"
chmod +x "$temporary_directory/bin/git"
path=("$temporary_directory/bin" $path)

workon() {
  source "$repository/.zfunc/workon"
}

w() { :; }

typeset -ga cld_arguments
cld() {
  cld_arguments=("$@")
}

cd "$repository"
workon --provider openai .tropos/skills/code

[[ ${cld_arguments[1]} == --provider ]]
[[ ${cld_arguments[2]} == openai ]]
[[ ${cld_arguments[3]} == '/implement @.tropos/skills/code' ]]

if workon --harness pi --provider openai --dry .tropos/skills/code \
  >"$temporary_directory/stdout" 2>"$temporary_directory/stderr"; then
  print -u2 'workon accepted --provider for the pi harness'
  exit 1
fi
grep -F -- '--provider requires --harness claude' \
  "$temporary_directory/stderr" >/dev/null

print 'workon checks passed'
