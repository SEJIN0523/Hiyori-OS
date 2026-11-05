#!/bin/bash
set -euo pipefail
fail() { echo "FAIL: $*" >&2; exit 1; }
[[ $(uname -m) == x86_64 ]] || fail 'amd64 host required'
. /etc/os-release
[[ $ID == debian && ${VERSION_CODENAME:-} == trixie ]] || fail 'Use a dedicated Debian 13/trixie VM'
for tool in lb debootstrap xorriso mksquashfs sha256sum mount chroot python3; do
    command -v "$tool" >/dev/null || fail "Missing tool: $tool (see docs/build.md)"
done
[[ $EUID == 0 ]] || fail 'Build requires root inside a dedicated VM; no automatic privilege escalation'
# Inspect capabilities without touching host block devices.
python3 - <<'PYCODE'
from pathlib import Path
caps = int(next(x.split()[1] for x in Path('/proc/self/status').read_text().splitlines() if x.startswith('CapEff:')), 16)
for bit, name in [(21, 'CAP_SYS_ADMIN (mount)'), (18, 'CAP_SYS_CHROOT')]:
    if not caps & (1 << bit):
        raise SystemExit('FAIL: missing ' + name)
PYCODE
available=$(df -Pk . | awk 'END {print $4}')
(( available >= 20 * 1024 * 1024 )) || fail 'At least 20 GiB free space required'
lb --version
printf '%s\n' 'Preflight passed; this does not prove ISO or firmware boot support.'
