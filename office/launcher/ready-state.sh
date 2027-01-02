#!/usr/bin/env bash
# Prints the address of the sign-in bridge if the Wine left running by ready.sh is there and is the right one; otherwise fails.
#   ready-state.sh --what   prints what it has to be right for: Soda, language, screen and monitors
. "${OFFICE365_CONF:-$HOME/.config/office365/environment.sh}" || exit 1
what() { echo "$O365_RUNNER $O365_LOCALE ${DISPLAY:-:0} $(timeout 5 xrandr --listmonitors 2>/dev/null | tr -s ' \n' '__')"; }
[ "${1:-}" != --what ] || { what; exit 0; }
{ read -r PID; read -r SOCK; read -r WHAT; } 2>/dev/null < "$HOME/.cache/office365/ready" || exit 1
[ "$WHAT" = "$(what)" ] || exit 1          # a monitor plugged since then: a new Wine, as always, and not one that may not know it
case "$PID" in ''|*[!0-9]*) exit 1 ;; esac
E="$(tr '\0' '\n' 2>/dev/null < "/proc/$PID/environ")" || exit 1
grep -qxF "WINEPREFIX=$O365_PREFIX" <<< "$E" && grep -qxF "SODA_IDENTITY_BRIDGE_SOCKET=$SOCK" <<< "$E" || exit 1
tr '\0' ' ' 2>/dev/null < "/proc/$PID/cmdline" | grep -q 'ready\.exe' || exit 1
# the programs outlive a wineserver that was killed alone: is the one of this prefix there? It works in a folder named after the prefix
K="/tmp/.wine-$(id -u)/server-$(stat -L -c %D "$O365_PREFIX")-$(printf %x "$(stat -L -c %i "$O365_PREFIX")")"
for p in $(pgrep -u "$(id -u)" -x wineserver); do [ "$(readlink "/proc/$p/cwd")" != "$K" ] || { echo "$SOCK"; exit 0; }; done
exit 1
