#!/bin/bash
# Configuration generation only: no root, mounts, or ISO creation.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
archive_areas=main
profile_options=()
if [[ ${1:-} == --x600 ]]; then
    archive_areas='main non-free-firmware'
    profile_options=(--firmware-chroot false --firmware-binary false --uefi-secure-boot enable)
    shift
fi
[[ $# == 1 && $1 != -* ]] || { echo "Usage: $0 [--x600] EMPTY_BUILD_DIRECTORY" >&2; exit 2; }
mkdir -p -- "$1"
work=$(cd -- "$1" && pwd -P)
[[ -z $(find "$work" -mindepth 1 -maxdepth 1 -print -quit) ]] || {
    echo 'Refusing to overwrite a nonempty build directory' >&2; exit 1;
}
cd "$work"
lb config --ignore-system-defaults --mode debian \
    --distribution trixie --architectures amd64 \
    --binary-images iso-hybrid --archive-areas "$archive_areas" \
    --bootloaders 'syslinux,grub-efi' --debian-installer none \
    --apt-secure true --apt-recommends false --security true --updates true \
    --mirror-bootstrap https://deb.debian.org/debian/ \
    --mirror-chroot https://deb.debian.org/debian/ \
    --mirror-chroot-security https://deb.debian.org/debian-security/ \
    --mirror-binary https://deb.debian.org/debian/ \
    --mirror-binary-security https://deb.debian.org/debian-security/ \
    --iso-application 'Hiyori OS' --iso-volume 'Hiyori 0.1 Alpha' \
    --bootappend-live 'boot=live components locales=ko_KR.UTF-8 keyboard-layouts=us keyboard-options=korean:ralt_hangul username=hiyori hostname=hiyori' \
    "${profile_options[@]}"
cp -a "$root/live-build/config/." config/
if [[ ${#profile_options[@]} != 0 ]]; then
    cp "$root/live-build/profiles/x600.list.chroot" config/package-lists/
    qa_dir=config/includes.chroot/usr/local/lib/hiyori-live-qa
    mkdir -p "$qa_dir"
    install -m 0755 "$root/scripts/collect-live-hardware.sh" "$root/scripts/measure-idle.py" "$qa_dir/"
fi
printf 'Configuration generated: %s/config\nNo ISO was built.\n' "$work"
