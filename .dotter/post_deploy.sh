#!/usr/bin/env bash

set -euo pipefail

# Install mise tools if missing
[[ -n "$(mise ls --missing -q 2>/dev/null)" ]] && mise install || true
[[ -n "$(mise ls --missing -q -C ~/.claude 2>/dev/null)" ]] && mise install -C ~/.claude || true
