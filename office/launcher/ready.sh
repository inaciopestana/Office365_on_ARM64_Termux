#!/usr/bin/env bash
# Leaves Wine, the services of Office and the sign-in bridge running while no app is open, so that Word, Excel and PowerPoint open sooner (docs/11).
#   ready.sh now       now, if no app is open
#   ready.sh login     called when the desktop opens
#   ready.sh closed    called when an app was closed: a new Wine for the next opening
#   ready.sh end       ends it, if no app is open
# Nothing here opens, closes or changes an Office app: with one open, it does nothing.
set -u
CONF="${OFFICE365_CONF:-$HOME/.config/office365/environment.sh}"
. "$CONF" 2>/dev/null || exit 0
HERE="$O365_DIR/launcher"; D="$HOME/.cache/office365"; M="$D/ready"; L="$D/ready.log"
mkdir -p "$D"
open_now() {  # is one of these programs of Office running in this prefix? without a name, any of them
  local p
  for p in $(pgrep -i -f "[\\\\/]Office16[\\\\/](${1:-[A-Za-z0-9]+})\\.EXE"); do
    tr '\0' '\n' 2>/dev/null < "/proc/$p/environ" | grep -qxF "WINEPREFIX=$O365_PREFIX" && return 0
  done
  return 1
}
APPS='WINWORD|EXCEL|POWERPNT|OUTLOOK|ONENOTE|MSACCESS|MSPUB'
MODE="${1:-now}"
[ "$MODE" = end ] || [ ! -e "$(dirname "$CONF")/ready-off" ] || exit 0
case "$MODE" in
  login)
    # the desktop comes first. Then the files that Office read the last time, one at a time and only when nobody else wants the storage
    sleep "${OFFICE365_READY_WAIT:-8}"
    [ ! -s "$D/files.txt" ] || ionice -t -c 3 nice -n 19 xargs -d '\n' cat < "$D/files.txt" > /dev/null 2>&1 & ;;
  closed)
    # someone who closes an app often opens another one; and with another app still open, this is done when that one is closed
    sleep "${OFFICE365_READY_WAIT:-6}"
    [ ! -e "$D/stopped" ] || exit 0         # office365 stop: until the next app or the next login
    ! open_now "$APPS" || exit 0
    for _ in $(seq 60); do open_now || break; sleep 2; done ;;      # helpers of Office that are still working
esac
# office365.py is installing or adjusting, and calls ready.sh when it finishes
busy() { pgrep -u "$(id -u)" -f 'office365\.py (install|adjust)|install-odt\.sh' > /dev/null; }
[ "$MODE" != now ] || for _ in $(seq 40); do busy || break; sleep 0.5; done
exec 8> "$D/menu.lock"        # the same lock as open.sh and office365.py: an app that is opening, an option that is changing or another ready.sh go first
case "$MODE" in
  end) flock -w 90 8 ;;
  now) flock -w 30 8 || exit 0 ;;      # an option was changed while another ready.sh was still working
  *) flock -n 8 || exit 0 ;;
esac
! open_now || exit 0
if [ "$MODE" = end ]; then
  [ -e "$M" ] || exit 0
  rm -f "$M"; bash "$HERE/stop.sh" > /dev/null 2>&1 8>&-; bash "$HERE/launch.sh" --stop > /dev/null 2>&1 8>&-; exit 0
fi
! command -v xrandr > /dev/null || timeout 5 xrandr --listmonitors > /dev/null 2>&1 || exit 0      # no screen: the desktop is not open
! busy || exit 0
rm -f "$D/stopped"
if [ "$MODE" != now ] && bash "$HERE/ready-state.sh" > /dev/null && [ "$(sed -n 4p "$M")" != used ]; then exit 0; fi      # it is ready, and nobody used it
# it keeps about 360 MB: not when the device is short of memory
if awk '/^MemAvailable:/ {exit !($2 < 1000000)}' /proc/meminfo; then echo "not now: less than 1 GB of memory is free" > "$L"; exit 0; fi
bash "$HERE/begin.sh" --ready > "$L" 2>&1 < /dev/null 8>&-
