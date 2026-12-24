#!/usr/bin/env bash
# Encerra o Wine deste prefixo com cuidado, sem kill -9 (que pode corromper o registro).
. "${OFFICE365_CONF:-$HOME/.config/office365/ambiente.sh}" || exit 1
export WINEPREFIX="$O365_PREFIXO"
"$O365_RUNNER/bin/wineserver" -k 2>/dev/null
timeout 15 "$O365_RUNNER/bin/wineserver" -w 2>/dev/null
echo "wineserver encerrado"
