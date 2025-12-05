#!/bin/bash
# Hook 4: Comprehensive validation on Stop

set -e

echo "Running comprehensive validation..."

# Type check entire project
pyright

echo "All checks passed"
