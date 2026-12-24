#!/usr/bin/env bash
# Stops this prefix's Wine gently, without kill -9 (which could corrupt the registry).
. "${OFFICE365_CONF:-$HOME/.config/office365/environment.sh}" || exit 1
export WINEPREFIX="$O365_PREFIX"
"$O365_RUNNER/bin/wineserver" -k 2>/dev/null
timeout 15 "$O365_RUNNER/bin/wineserver" -w 2>/dev/null
echo "wineserver stopped"
