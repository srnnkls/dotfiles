#!/usr/bin/env bash
[[ -n "$(mise ls --missing -q)" ]] && mise install || true
[[ -n "$(mise ls --missing -q -C ~/.claude)" ]] && mise install -C ~/.claude || true
