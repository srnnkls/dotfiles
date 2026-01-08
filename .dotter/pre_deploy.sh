#!/usr/bin/env bash

set -euo pipefail

DOTFILES="{{dotter.current_dir}}"

mise x -- openskills sync -y -o "$DOTFILES/.opencode/AGENTS.md" > /dev/null
