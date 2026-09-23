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

typeset -ga claude_arguments
claude() {
  claude_arguments=("$@")
}

mkdir -p "$temporary_directory/work/.tropos/skills/code"
cd "$temporary_directory/work"
workon .tropos/skills/code

[[ ${claude_arguments[1]} == '/implement @.tropos/skills/code' ]]

workon --harness gpt .tropos/skills/code

[[ ${claude_arguments[1]} == --model ]]
[[ ${claude_arguments[2]} == 'gpt-5.6-sol[1m]' ]]
[[ ${claude_arguments[3]} == '/implement @.tropos/skills/code' ]]

workon --harness gpt -m gpt-5.6-luna --effort high .tropos/skills/code

[[ ${claude_arguments[1]} == --model ]]
[[ ${claude_arguments[2]} == gpt-5.6-luna ]]
[[ ${claude_arguments[3]} == --effort ]]
[[ ${claude_arguments[4]} == high ]]

print 'workon checks passed'
