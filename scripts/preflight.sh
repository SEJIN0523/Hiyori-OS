#!/bin/bash
set -euo pipefail
fail() { echo "FAIL: $*" >&2; exit 1; }
mode=${1:---build}
[[ $# -le 1 && ( $mode == --build || $mode == --config-only ) ]] || fail 'Usage: preflight.sh [--build|--config-only]'
[[ $(uname -m) == x86_64 ]] || fail 'amd64 host required'
# shellcheck source=/dev/null
. /etc/os-release
[[ $ID == debian && ${VERSION_CODENAME:-} == trixie ]] || fail 'Use a dedicated Debian 13/trixie VM'
tools=(lb apt-get apt-cache python3)
if [[ $mode == --build ]]; then
    tools+=(debootstrap xorriso mksquashfs sha256sum mount chroot \
        cpio gzip xz zstd mcopy mkfs.vfat grub-mkstandalone)
fi
missing=0
for tool in "${tools[@]}"; do
    if ! command -v "$tool" >/dev/null; then
        echo "FAIL: Missing tool: $tool (see docs/build.md)" >&2
        missing=1
    fi
done
if [[ $mode == --build && $EUID != 0 ]]; then
    echo 'FAIL: Build requires root inside a dedicated VM; no automatic privilege escalation' >&2
    missing=1
fi
(( missing == 0 )) || exit 1
lb --version
if [[ $mode == --config-only ]]; then
    echo 'Configuration prerequisites passed; root/build capabilities were not checked.'
    exit 0
fi
# Inspect capabilities without touching host block devices.
python3 - <<'PYCODE'
from pathlib import Path
caps = int(next(x.split()[1] for x in Path('/proc/self/status').read_text().splitlines() if x.startswith('CapEff:')), 16)
for bit, name in [(0, 'CAP_CHOWN'), (1, 'CAP_DAC_OVERRIDE'), (6, 'CAP_SETGID'),
                  (7, 'CAP_SETUID'), (18, 'CAP_SYS_CHROOT'),
                  (21, 'CAP_SYS_ADMIN (mount)'), (27, 'CAP_MKNOD')]:
    if not caps & (1 << bit):
        raise SystemExit('FAIL: missing ' + name)
PYCODE
available=$(df -Pk . | awk 'END {print $4}')
(( available >= 20 * 1024 * 1024 )) || fail 'At least 20 GiB free space required'
[[ -e /dev/loop-control ]] || echo 'NOTE: no loop-control device; image stages may require additional host support.'
printf '%s\n' 'Preflight passed; this does not prove ISO or firmware boot support.'
