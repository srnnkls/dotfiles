---
description: Open files (or cwd) in the Emacs server
allowed-tools: Bash(emacsclient:*)
argument-hint: "[files...]"
---

!`set -- $ARGUMENTS; emacsclient -n -a '' "${@:-.}"`

$ARGUMENTS
