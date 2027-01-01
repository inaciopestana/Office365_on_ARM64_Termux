#!/usr/bin/env bash
# Prints the address of the sign-in bridge if the Wine left running by ready.sh is there and is the right one; otherwise fails.
. "${OFFICE365_CONF:-$HOME/.config/office365/environment.sh}" || exit 1
{ read -r PID; read -r SOCK; read -r WHAT; } 2>/dev/null < "$HOME/.cache/office365/ready" || exit 1
[ "$WHAT" = "$O365_RUNNER $O365_LOCALE ${DISPLAY:-:0}" ] || exit 1
case "$PID" in ''|*[!0-9]*) exit 1 ;; esac
E="$(tr '\0' '\n' 2>/dev/null < "/proc/$PID/environ")" || exit 1
grep -qxF "WINEPREFIX=$O365_PREFIX" <<< "$E" && grep -qxF "SODA_IDENTITY_BRIDGE_SOCKET=$SOCK" <<< "$E" || exit 1
tr '\0' ' ' 2>/dev/null < "/proc/$PID/cmdline" | grep -q 'ready\.exe' || exit 1
echo "$SOCK"
