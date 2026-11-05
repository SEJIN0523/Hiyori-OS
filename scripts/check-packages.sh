#!/bin/bash
# Uses the host's configured, previously authenticated APT indexes. No installation.
set -euo pipefail
export LC_ALL=C
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mapfile -t packages < <(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' \
    "$root/live-build/config/package-lists/desktop.list.chroot")
missing=0
for package in "${packages[@]}"; do
    candidate=$(apt-cache policy "$package" | awk '/Candidate:/ { print $2; exit }')
    if [[ -z $candidate || $candidate == '(none)' ]]; then
        echo "FAIL: no APT candidate for $package" >&2
        missing=1
    else
        printf '%s\t%s\n' "$package" "$candidate"
    fi
done
(( missing == 0 )) || exit 1
apt-get --simulate --no-install-recommends install "${packages[@]}"
echo 'Package simulation passed; the actual live-build chroot still requires validation.'
