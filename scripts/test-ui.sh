#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
runner=${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}
[[ -x $runner ]] || {
    echo 'Qt6 qmltestrunner missing; install qt6-declarative-dev-tools and qml6-module-qttest.' >&2
    exit 1
}
# Headless component test, not a boot, PAM, or full desktop session test.
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    "$runner" -input "$root/tests/tst_login.qml" "$@"
