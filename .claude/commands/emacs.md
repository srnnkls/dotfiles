---
description: Open files (or cwd) in the Emacs server
allowed-tools: Bash(emacsclient:*), Bash(open:*)
argument-hint: "[files...]"
---

<!-- TODO(emacs-mac#138): drop `&& open -a` once native focus ships — https://github.com/jdtsmith/emacs-mac/pull/138 -->
!`set -- $ARGUMENTS; emacsclient -n -a '' "${@:-.}" && open -a /Applications/Emacs.app`

$ARGUMENTS
