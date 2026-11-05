#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
for script in "$root"/scripts/*.sh; do bash -n "$script"; done
python3 "$root/tests/test_config.py"
if command -v shellcheck >/dev/null; then
    shellcheck -S warning "$root"/scripts/*.sh
else
    echo 'SKIP: shellcheck is not installed'
fi
