#!/bin/bash
# Configuration generation only: no root, mounts, or ISO creation.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
[[ $# == 1 ]] || { echo "Usage: $0 EMPTY_BUILD_DIRECTORY" >&2; exit 2; }
mkdir -p -- "$1"
work=$(cd -- "$1" && pwd -P)
[[ -z $(find "$work" -mindepth 1 -maxdepth 1 -print -quit) ]] || {
    echo 'Refusing to overwrite a nonempty build directory' >&2; exit 1;
}
cd "$work"
lb config --ignore-system-defaults --mode debian \
    --distribution trixie --architectures amd64 \
    --binary-images iso-hybrid --archive-areas main \
    --bootloaders 'syslinux,grub-efi' --debian-installer none \
    --apt-secure true --apt-recommends false --security true --updates true \
    --mirror-bootstrap https://deb.debian.org/debian/ \
    --mirror-chroot https://deb.debian.org/debian/ \
    --mirror-chroot-security https://deb.debian.org/debian-security/ \
    --mirror-binary https://deb.debian.org/debian/ \
    --mirror-binary-security https://deb.debian.org/debian-security/ \
    --iso-application 'Hiyori OS' --iso-volume 'Hiyori 0.1 Alpha' \
    --bootappend-live 'boot=live components locales=ko_KR.UTF-8 keyboard-layouts=us username=hiyori hostname=hiyori'
cp -a "$root/live-build/config/." config/
printf 'Configuration generated: %s/config\nNo ISO was built.\n' "$work"
