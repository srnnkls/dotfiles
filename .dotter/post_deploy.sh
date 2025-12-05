#!/usr/bin/env bash
mise trust ~/.config/mise/config.toml
mise install

mise trust ~/.claude/mise.toml
mise install -C ~/.claude
