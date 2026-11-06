#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
[[ $# == 0 || ( $# == 1 && $1 == --x600 ) ]] || {
    echo "Usage: $0 [--x600]" >&2; exit 2;
}
artifact_variant=amd64
if [[ $# == 1 ]]; then
    artifact_variant=amd64-x600
fi
cd "$root"
# Log failures from static checks and preflight as well as the build itself.
mkdir -p "$root/artifacts"
log="$root/artifacts/build-$(date -u +%Y%m%dT%H%M%SZ)-$$.log"
printf 'Log: %s\n' "$log"
run_build() {
    "$root/scripts/test-config.sh"
    "$root/scripts/preflight.sh" --build
    "$root/scripts/check-packages.sh" "$@"
    mkdir -p "$root/build"
    work=$(mktemp -d "$root/build/run.XXXXXXXX")
    printf 'Build directory: %s\n' "$work"
    git -C "$root" rev-parse HEAD
    if [[ -n $(git -C "$root" status --porcelain=v1) ]]; then
        echo 'NOTE: working-tree changes are present; the commit alone does not describe these sources.'
    fi
    lb --version
    "$root/scripts/configure-iso.sh" "$@" "$work"
    cd "$work"
    lb build
    iso="$work/live-image-amd64.hybrid.iso"
    [[ -s $iso ]] || { echo "Expected ISO missing: $iso" >&2; return 1; }
    output="$root/artifacts/hiyori-os-0.1-alpha-$artifact_variant-$(basename "$work").iso"
    cp -- "$iso" "$output"
    sha256sum "$output" | tee "$output.sha256"
    stat -c '%n %s bytes' "$output"
    if [[ -x "$work/chroot/usr/bin/dpkg-query" ]]; then
        chroot "$work/chroot" dpkg-query -W > "$output.packages"
    fi
    echo 'ISO generated. BIOS/UEFI and desktop functionality still require VM testing.'
}
# Keep errexit inside the build subprocess and preserve command and log errors.
set +e
(set -e; run_build "$@") 2>&1 | tee "$log"
statuses=("${PIPESTATUS[@]}")
set -e
if (( statuses[0] != 0 )); then
    printf 'Build stopped (exit %s). Inspect %s\n' "${statuses[0]}" "$log" >&2
    exit "${statuses[0]}"
fi
exit "${statuses[1]}"
