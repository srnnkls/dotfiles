#!/bin/bash
# Hook 3: Discover exceptions in edited module

FILE_PATH=$(jq -r '.tool_input.file_path')

# Only run on Python files
if [[ "$FILE_PATH" == *.py ]]; then
    work-repo discover -b -l -f json "$FILE_PATH"
fi
