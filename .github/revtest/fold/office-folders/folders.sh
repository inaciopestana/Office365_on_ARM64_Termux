#!/usr/bin/env bash
# Which folders Word goes through while it opens. About 1 minute. Word opens and closes by itself; nothing is changed.
# The result has only folders of Windows, of Office and of its fonts; the others appear as <other>, and no name of a document is written.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ENVF="$HOME/.config/office365/environment.sh"
[ "$(id -u)" != 0 ] || { echo "[stop] run it as your own user, not as root"; exit 1; }
[ -f "$ENVF" ] || { echo "[stop] Office 365 was not found ($ENVF)"; exit 1; }
. "$ENVF"; export DISPLAY="${DISPLAY:-:0}"; C="$HOME/.cache/office365"; L="$O365_DIR/launcher"; APPS="${APPS:-WINWORD EXCEL POWERPNT}"
pids() { local p; for p in $(pgrep -f "(${1:-WINWORD|EXCEL|POWERPNT|OUTLOOK|ONENOTE|MSACCESS|MSPUB})\.EXE"); do { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -xF "WINEPREFIX=$O365_PREFIX" > /dev/null && echo "$p"; done; }
[ -z "$(pids)" ] || { echo "[stop] save and close Word, Excel and PowerPoint first"; exit 1; }
O="$(mktemp -d)"; D="${OUT:-/mnt/sdcard/Download}"; [ -w "$D" ] || D="$HOME"
say() { printf '%s\n' "$*" | tee -a "$O/times.txt"; }
up() { cut -d" " -f1 /proc/uptime; }
W() { WINEPREFIX="$O365_PREFIX" WINEDEBUG=-all FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu" timeout 90 "$O365_RUNNER/bin/wine" "$@" > /dev/null 2>&1; }
trap 'rm -f "$C/stopping"' EXIT; trap 'exit 130' INT TERM HUP
on() { [ -f "$L/ready-state.sh" ] && [ ! -e "$HOME/.config/office365/ready-off" ]; }
calm() { local i; ! on || for i in $(seq 40); do bash "$L/ready-state.sh" > /dev/null 2>&1 && [ "$(sed -n 4p "$C/ready")" != used ] && break; sleep 1; done; sleep 2; }
shut() { : > "$C/stopping"; W taskkill /IM "$1.EXE"; for _ in $(seq 60); do [ -n "$(pids "$1")" ] || break; sleep 0.25; done; [ -z "$(pids "$1")" ] || { say "  (it did not close by itself)"; bash "$L/stop.sh" > /dev/null 2>&1; }
  for _ in $(seq 40); do pgrep -u "$(id -u)" -f "launcher/open\.sh $1" > /dev/null || break; sleep 0.25; done; rm -f "$C/stopping"; }
say "About 2 minutes. The apps open and close by themselves, a little slower than usual. Do not touch anything until the end."
n=0; for a in $APPS; do
  say "[$((n * 30))%] $a"; n=$((n + 1)); calm; : > "$O/mark"; t="$(up)"
  WINEDEBUG="err+all,fixme-all,+loaddll,+file,+timestamp" setsid bash "$L/open.sh" "$a" > /dev/null 2>&1 < /dev/null &
  sleep 0.05; python3 "$HERE/files/watch.py" open "$a" "$O365_PREFIX" "$t" "$a" | grep -v "^DETAIL\|^ROW" | tee -a "$O/times.txt"; sleep 2; shut "$a"
  F="$(find "$C" -maxdepth 1 -name 'opening-*.log' -newer "$O/mark" | sort | tail -1)"
  if [ -n "$F" ]; then python3 "$HERE/files/folders.py" "$F" "$O/$a-folders.txt"; sed -i '/:trace:file:/d' "$F"; else say "  [warning] the messages of Wine were not found"; fi   # these messages have names of files: they do not stay
done
rm -f "$O/mark"; basename "$O365_RUNNER" > "$O/soda.txt"; find "$O365_PREFIX"/drive_c/users/*/AppData/Local/Microsoft/FontCache -type d 2>/dev/null | wc -l | sed 's/$/ folders of fonts of the cloud/' >> "$O/times.txt"
python3 - "$O" "$D/folders.zip" <<'P'
import os, sys, zipfile
with zipfile.ZipFile(sys.argv[2], "w", zipfile.ZIP_DEFLATED) as z:
    for n in sorted(os.listdir(sys.argv[1])): z.write(os.path.join(sys.argv[1], n), n)
print("[100%%] done. The result is in %s (%d KB)" % (sys.argv[2], os.path.getsize(sys.argv[2]) // 1024 + 1))
P
rm -f "$O"/*; rmdir "$O"
