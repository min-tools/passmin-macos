#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -eq 0 && -f private/build.py ]]; then
    exec python3 private/build.py
fi
exec python3 scripts/build.py "$@"
