#!/usr/bin/env bash
# Used by the menu and by files: opens one app at a time and shows errors in a window.
# usage: open.sh WINWORD|EXCEL|POWERPNT
. "${OFFICE365_CONF:-$HOME/.config/office365/environment.sh}" || exit 1
APP="${1:-WINWORD}"; D="$HOME/.cache/office365"; L="$D/menu-$APP.log"
mkdir -p "$D"
running() {
  local p
  for p in $(pgrep -f "$APP\.EXE"); do
    tr '\0' '\n' < "/proc/$p/environ" 2>/dev/null | grep -qxF "WINEPREFIX=$O365_PREFIX" && return 0
  done
  return 1
}
# one at a time: opening two together would make the start of the second bring down the first
exec 9> "$D/menu.lock"
flock -w 90 9
bash "$O365_DIR/launcher/begin.sh" "$APP" > "$L" 2>&1 9>&- &
pid=$!
for _ in $(seq 120); do
  kill -0 "$pid" 2>/dev/null || break
  running && break
  sleep 0.5
done
exec 9>&-
wait "$pid"
setsid bash "$O365_DIR/launcher/ready.sh" closed > /dev/null 2>&1 < /dev/null &
M="$(grep -a -E '^[A-Z]+ crashed while opening [0-9]+ times|\[error\]' "$L" | tail -n 1 | sed 's/\x1b\[[0-9;]*m//g')"
[ -n "$M" ] || exit 0
echo "$M" >&2
if command -v zenity >/dev/null; then zenity --error --title="Office 365" --no-markup --text="$M" 2>/dev/null
elif command -v notify-send >/dev/null; then notify-send -i dialog-error "Office 365" "$M"
elif command -v xmessage >/dev/null; then xmessage "$M"; fi
exit 1
