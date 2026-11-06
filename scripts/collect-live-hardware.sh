#!/bin/bash
# Reads the current Live session and writes a report to stdout.
set -eu
export LC_ALL=C
# LXQt's regular-user PATH can omit Debian's administrative tool directories.
export PATH="$PATH:/usr/sbin:/sbin"

if ! grep -Eq '(^| )boot=live( |$)' /proc/cmdline || ! mountpoint -q /run/live/medium; then
    echo 'Run this from the booted Hiyori Live system.' >&2
    exit 2
fi

report() {
    local label=$1
    shift
    printf '\n## %s\n' "$label"
    if ! command -v "$1" >/dev/null; then
        printf 'Unavailable: %s\n' "$1"
    elif "$@"; then
        :
    else
        printf 'Command did not complete successfully: %s\n' "$1"
    fi
}

printf 'Hiyori Live hardware report, %s\n' "$(date -u +%FT%TZ)"
printf 'Kernel: %s\n' "$(uname -rm)"
printf 'Command line: %s\n' "$(cat /proc/cmdline)"
for name in board_vendor board_name product_name bios_version; do
    path="/sys/class/dmi/id/$name"
    if [[ -r $path ]]; then
        printf '%s: %s\n' "$name" "$(cat "$path")"
    fi
done
if [[ -d /sys/firmware/efi ]]; then
    echo 'Boot mode: UEFI'
    for variable in SecureBoot SetupMode; do
        path="/sys/firmware/efi/efivars/$variable-8be4df61-93ca-11d2-aa0d-00e098032b8c"
        if [[ -r $path ]]; then
            printf '%s: %s\n' "$variable" "$(od -An -j4 -N1 -tu1 "$path" | tr -d ' ')"
        else
            printf '%s: unavailable\n' "$variable"
        fi
    done
else
    echo 'Boot mode: legacy BIOS'
fi

report 'Visible storage and mounts' lsblk -e 7 -o NAME,TYPE,TRAN,RM,RO,SIZE,FSTYPE,MOUNTPOINTS
report 'Active swap' cat /proc/swaps
report 'Live medium' findmnt --mountpoint /run/live/medium
report 'PCI IDs and drivers' lspci -nnk
report 'USB IDs' lsusb
report 'USB topology and speeds' lsusb -t
report 'Network interfaces' nmcli -t -f DEVICE,TYPE,STATE device status
report 'Radio blocks' rfkill list
for path in /sys/class/net/*; do
    if [[ -e $path/device && $(cat "$path/type") == 1 && ! -d $path/wireless && ! -e $path/phy80211 ]]; then
        report "Network driver (${path##*/})" ethtool -i "${path##*/}"
        report "Ethernet link (${path##*/})" ethtool "${path##*/}"
    fi
done
if [[ -n ${DISPLAY:-} ]]; then
    report 'X11 display modes' xrandr --current
    if command -v glxinfo >/dev/null; then
        report 'OpenGL renderer' timeout 10 glxinfo -B
    else
        echo 'Unavailable: glxinfo'
    fi
fi
report 'PipeWire devices' wpctl status
report 'Suspend states' cat /sys/power/mem_sleep /sys/power/state
report 'Kernel and system startup' systemd-analyze time
report 'Live storage use' df -B1 / /run/live/medium
report 'Memory' free -m
report 'Largest processes by RSS' bash -c 'ps -eo comm,rss,pcpu --sort=-rss | head -n 16'
report 'Selected kernel messages, when permitted' journalctl -b -k --no-pager --quiet \
    --grep='amdgpu|r8169|iwlwifi|rtw|mt76|ath1[012]k|brcmfmac|firmware|snd_hda|xhci|PM: suspend|ACPI.*(Error|Warning)'
