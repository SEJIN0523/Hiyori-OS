#!/bin/bash
# Run inside an active, unprivileged Live X11 session after SDDM signs in.
set -euo pipefail

case ${1:-} in
    auto) expected_service=sddm-autologin ;;
    manual) expected_service=sddm ;;
    *) echo 'Usage: check-live-login.sh auto|manual' >&2; exit 2 ;;
esac

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
read -r -a boot_options < /proc/cmdline
[[ " ${boot_options[*]} " == *' boot=live '* ]] || fail 'Expected a Live boot'
[[ $EUID != 0 && $(id -un) == hiyori ]] || fail 'Run as the Live hiyori account'
[[ $(getent passwd hiyori | cut -d: -f6) == "$HOME" && -O $HOME ]] || fail 'Live home is missing or has the wrong owner'
[[ ${XDG_SESSION_TYPE:-} == x11 && ${XDG_CURRENT_DESKTOP:-} == LXQt ]] || fail 'Expected an LXQt X11 session'
session=${XDG_SESSION_ID:?No logind session ID}
[[ $(loginctl show-session "$session" -p Active --value) == yes ]] || fail 'Live session is not active'
service=$(loginctl show-session "$session" -p Service --value)
[[ $service == "$expected_service" ]] || fail "Expected $expected_service, got $service"
printf 'PASS: hiyori uid=%s session=%s service=%s desktop=%s\n' "$EUID" "$session" "$service" "$XDG_CURRENT_DESKTOP"
