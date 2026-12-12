#!/usr/bin/bash
# One-boot comparison for the stock Early 2015 13-inch MacBook Pro in Korea.
# Run from a local terminal: sudo bash a1502.sh
# Reboot to return to Fedora's normal timezone selection. No disk settings change.
set -eu -o pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
die() { echo "$*" >&2; exit 1; }
[[ $EUID == 0 ]] || die 'Run locally with sudo bash a1502.sh'
[[ $(cat /sys/class/dmi/id/product_name) == MacBookPro12,1 ]] || die 'Different Mac model'
for cmd in iw nmcli udevadm awk; do command -v "$cmd" >/dev/null || die "Missing $cmd"; done
shopt -s nullglob
phys=(/sys/class/ieee80211/phy*)
[[ ${#phys[@]} == 1 ]] || die 'Expected a single Wi-Fi radio'
pci=$(readlink -e "${phys[0]}/device")
bdf=${pci##*/}
driver=$(readlink -e "$pci/driver")
[[ $driver == /sys/bus/pci/drivers/brcmfmac && $pci == /sys/devices/* ]] || die 'Expected PCI brcmfmac'
[[ $(cat "$pci/vendor" "$pci/device" "$pci/subsystem_vendor" "$pci/subsystem_device" | paste -sd :) == 0x14e4:0x43ba:0x106b:0x0133 ]] || die 'Different AirPort board'
devs=("$pci"/net/*)
[[ ${#devs[@]} == 1 ]] || die 'Expected a single station interface'
dev=${devs[0]##*/}
[[ $(nmcli -g GENERAL.STATE device show "$dev") == 30* ]] || die 'Requires disconnected Wi-Fi with radio on'
domain() { iw reg get | awk '/^country / && !seen++ {sub(/:.*/, "", $2); print $2}'; }
case "$(domain)" in KR|00) ;; *) die 'Expected KR or world default';; esac
rule=85-regulatory.rules
src=/usr/lib/udev/rules.d/$rule
dst=/run/udev/rules.d/$rule
for file in /etc/sysconfig/regdomain /etc/udev/rules.d/$rule /usr/local/lib/udev/rules.d/$rule "$dst"; do
    [[ ! -e $file && ! -L $file ]] || die "Existing override: $file"
done
[[ $(awk '!/^[[:space:]]*(#|$)/' "$src") == 'SUBSYSTEM=="ieee80211", ACTION=="add", RUN+="/usr/sbin/setregdomain"' ]] || die 'Unexpected Fedora rule'
summary() {
    echo "Global: $(domain)"
    iw list | awk '/MHz \[/ && !/disabled/ {printf "%s ", $4; n++} END {print " enabled:", n+0}'
}
echo 'Before'
summary
mkdir -p /run/udev/rules.d
tmp=$(mktemp /run/udev/rules.d/.hiyori.XXXXXXXX)
restore() {
    if [[ ! -L $pci/driver ]]; then
        echo "$bdf" > "$driver/bind" || echo 'Reboot to reattach the card' >&2
    fi
    if [[ $tmp -ef $dst ]]; then
        rm -f -- "$dst"
        udevadm control --reload || echo 'Reboot to reload udev' >&2
    fi
    rm -f -- "$tmp"
}
trap restore EXIT
trap 'exit 1' INT TERM HUP
# Skip only Fedora's timezone hint for this PCI address while reprobed.
# Preserve the signed regdb, firmware channel limits, and all other udev rules.
{
    printf 'SUBSYSTEM=="ieee80211", ACTION=="add", KERNELS=="%s", GOTO="hiyori_end"\n' "$bdf"
    cat "$src"
    printf '\nLABEL="hiyori_end"\n'
} > "$tmp"
ln -T "$tmp" "$dst"
udevadm control --reload
echo "$bdf" > "$driver/unbind"
udevadm settle --timeout=10
iw reg set 00
sleep 1
[[ $(domain) == 00 ]] || die 'World default unavailable; reboot to restore'
echo "$bdf" > "$driver/bind"
for n in {1..15}; do
    [[ -d $pci/ieee80211 && -d $pci/net ]] && break
    sleep 1
done
udevadm settle --timeout=10
sleep 3
[[ -d $pci/ieee80211 ]] || die 'Radio did not return; reboot to restore'
echo 'After (temporary, reboot to restore)'
summary
if freq=$(nmcli -t -f FREQ device wifi list --rescan yes); then
    awk 'NF {n++} END {print "Visible BSS:", n+0}' <<< "$freq"
else
    echo "NetworkManager scan unavailable; check Wi-Fi menu in 10 seconds"
fi
