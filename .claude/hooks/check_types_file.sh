#!/bin/bash
# Hook 2: Type check single file

FILE_PATH=$(jq -r '.tool_input.file_path')

# Only run on Python files
if [[ "$FILE_PATH" == *.py ]]; then
    if ! pyright "$FILE_PATH" 2>&1; then
        exit 2  # Block and feed errors back to Claude
    fi
fi

exit 0
