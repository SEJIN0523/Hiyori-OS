#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
for script in "$root"/scripts/*.sh; do bash -n "$script"; done
for hook in "$root"/live-build/config/hooks/normal/*.hook.chroot; do sh -n "$hook"; done
python3 -m unittest discover -s "$root/tests" -p 'test_*.py' -v
if command -v shellcheck >/dev/null; then
    shellcheck -S warning "$root"/scripts/*.sh
    shellcheck -S warning "$root"/live-build/config/hooks/normal/*.hook.chroot
else
    echo 'SKIP: shellcheck is not installed'
fi
