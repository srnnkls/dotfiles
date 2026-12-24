#!/usr/bin/env bash
# CLAUDE_ENV_FILE reaches Claude Code's Bash tool only, not hooks or the status line.
eval "$(mise hook-env -q -s bash 2>/dev/null </dev/null)" 2>/dev/null
exec "$@"
