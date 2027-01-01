#!/usr/bin/env bash
# Prints the address of the sign-in bridge if the Wine left running by ready.sh is there and is the right one; otherwise fails.
. "${OFFICE365_CONF:-$HOME/.config/office365/environment.sh}" || exit 1
{ read -r PID; read -r SOCK; read -r WHAT; } 2>/dev/null < "$HOME/.cache/office365/ready" || exit 1
[ "$WHAT" = "$O365_RUNNER $O365_LOCALE ${DISPLAY:-:0}" ] || exit 1
case "$PID" in ''|*[!0-9]*) exit 1 ;; esac
E="$(tr '\0' '\n' 2>/dev/null < "/proc/$PID/environ")" || exit 1
grep -qxF "WINEPREFIX=$O365_PREFIX" <<< "$E" && grep -qxF "SODA_IDENTITY_BRIDGE_SOCKET=$SOCK" <<< "$E" || exit 1
tr '\0' ' ' 2>/dev/null < "/proc/$PID/cmdline" | grep -q 'ready\.exe' || exit 1
# the programs outlive a wineserver that was killed alone: is the one of this prefix there? It works in a folder named after the prefix
K="/tmp/.wine-$(id -u)/server-$(stat -L -c %D "$O365_PREFIX")-$(printf %x "$(stat -L -c %i "$O365_PREFIX")")"
for p in $(pgrep -u "$(id -u)" -x wineserver); do [ "$(readlink "/proc/$p/cwd")" != "$K" ] || { echo "$SOCK"; exit 0; }; done
exit 1
