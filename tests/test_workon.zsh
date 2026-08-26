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
workon .tropos/skills/code

[[ ${cld_arguments[1]} == '/implement @.tropos/skills/code' ]]

workon --harness gpt .tropos/skills/code

[[ ${cld_arguments[1]} == --model ]]
[[ ${cld_arguments[2]} == 'gpt-5.6-sol[1m]' ]]
[[ ${cld_arguments[3]} == '/implement @.tropos/skills/code' ]]

workon --harness gpt -m gpt-5.6-luna --effort high .tropos/skills/code

[[ ${cld_arguments[1]} == --model ]]
[[ ${cld_arguments[2]} == gpt-5.6-luna ]]
[[ ${cld_arguments[3]} == --effort ]]
[[ ${cld_arguments[4]} == high ]]

print 'workon checks passed'
