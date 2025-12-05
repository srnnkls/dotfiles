#!/bin/bash
# Hook 1: Auto-format Python files with Ruff

FILE_PATH=$(jq -r '.tool_input.file_path')

# Only run on Python files
if [[ "$FILE_PATH" == *.py ]]; then
    ruff format "$FILE_PATH"
fi
