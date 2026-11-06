#!/bin/bash
# Uses the host's configured, previously authenticated APT indexes. No installation.
set -euo pipefail
export LC_ALL=C
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
[[ $# == 0 || ( $# == 1 && $1 == --x600 ) ]] || {
    echo "Usage: $0 [--x600]" >&2; exit 2;
}
lists=("$root/live-build/config/package-lists/desktop.list.chroot")
if [[ $# == 1 ]]; then
    lists+=("$root/live-build/profiles/x600.list.chroot")
fi
mapfile -t packages < <(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' "${lists[@]}")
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
