#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
"$root/scripts/test-config.sh"
"$root/scripts/preflight.sh"
# Use a fresh directory, never clean or overwrite an existing build.
mkdir -p "$root/build" "$root/artifacts"
work=$(mktemp -d "$root/build/run.XXXXXXXX")
log="$root/artifacts/$(basename "$work").log"
printf 'Build directory: %s\nLog: %s\n' "$work" "$log"
exec > >(tee -a "$log") 2>&1
cd "$work"
# Abort before building if this installed lb rejects an option.
lb config --mode debian --distribution trixie --architectures amd64 \
    --binary-images iso-hybrid --archive-areas main \
    --bootloaders 'syslinux,grub-efi' \
    --debian-installer false --iso-application 'Hiyori OS' \
    --iso-volume 'Hiyori 0.1 Alpha' \
    --bootappend-live 'boot=live components locales=ko_KR.UTF-8 keyboard-layouts=us username=hiyori hostname=hiyori'
cp -a "$root/live-build/config/." config/
# APT solver validates the complete required package set against signed indexes.
# Host must use Debian trixie main + security sources (see docs/build.md).
mapfile -t packages < <(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' "$root/live-build/config/package-lists/desktop.list.chroot")
apt-get --simulate --no-install-recommends install "${packages[@]}"
lb build
iso="$work/live-image-amd64.hybrid.iso"
[[ -s $iso ]] || { echo "Expected ISO missing: $iso" >&2; exit 1; }
output="$root/artifacts/hiyori-os-0.1-alpha-amd64-$(basename "$work").iso"
cp -- "$iso" "$output"
sha256sum "$output" | tee "$output.sha256"
stat -c '%n %s bytes' "$output"
echo 'ISO generated. BIOS/UEFI and desktop functionality still require VM testing.'
