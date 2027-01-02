#!/usr/bin/env bash
# PowerPoint without the 4 seconds of wait: before and after, with the corrected file only during the test. About 3 minutes.
# It also notes where the service of Office (OfficeClickToRun) works when an app opens. The result has times and places in programs, no documents.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ENVF="$HOME/.config/office365/environment.sh"
[ "$(id -u)" != 0 ] || { echo "[stop] run it as your own user, not as root"; exit 1; }
[ -f "$ENVF" ] || { echo "[stop] Office 365 was not found ($ENVF)"; exit 1; }
. "$ENVF"; export DISPLAY="${DISPLAY:-:0}"; C="$HOME/.cache/office365"; L="$O365_DIR/launcher"
OLDSUM="${OLDSUM:-4f4d414508fa7f103978b29f67ef9cdfd91718ed487ae9e9c3357949034c840d}"
F="$O365_RUNNER/lib/wine/aarch64-unix/win32u.so"; K="$F.before-palette"
pids() { local p; for p in $(pgrep -f "(${1:-WINWORD|EXCEL|POWERPNT|OUTLOOK|ONENOTE|MSACCESS|MSPUB})\.EXE"); do { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -xF "WINEPREFIX=$O365_PREFIX" > /dev/null && echo "$p"; done; }
[ -z "$(pids)" ] || { echo "[stop] save and close Word, Excel and PowerPoint first"; exit 1; }
sum() { sha256sum < "$1" | cut -d" " -f1; }
# a test that was interrupted by force: first put the file back
[ ! -f "$K" ] || [ "$(sum "$K")" != "$OLDSUM" ] || mv -f "$K" "$F"
[ "$(sum "$F")" = "$OLDSUM" ] || { echo "[stop] this test is for the Soda soda-office365-r9, and the one in use is another ($(basename "$O365_RUNNER")). Nothing was changed."; exit 1; }
O="$(mktemp -d)"; D="${OUT:-/mnt/sdcard/Download}"; [ -w "$D" ] || D="$HOME"
say() { printf '%s\n' "$*" | tee -a "$O/times.txt"; }
up() { cut -d" " -f1 /proc/uptime; }
W() { WINEPREFIX="$O365_PREFIX" WINEDEBUG=-all FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu" timeout 60 "$O365_RUNNER/bin/wine" "$@" > /dev/null 2>&1; }
on() { [ -f "$L/ready-state.sh" ] && [ ! -e "$HOME/.config/office365/ready-off" ]; }
halt() { ! on || bash "$L/ready.sh" end > /dev/null 2>&1; bash "$L/stop.sh" > /dev/null 2>&1; }
begin() { ! on || bash "$L/ready.sh" now > /dev/null 2>&1; }
back() { rm -f "$C/stopping"; if [ -f "$K" ]; then halt; mv -f "$K" "$F"; begin; fi; }
trap back EXIT; trap 'exit 130' INT TERM HUP
shut() { # closes an app normally; nothing was typed in it
  : > "$C/stopping"; W taskkill /IM "$1.EXE"; for _ in $(seq 60); do [ -n "$(pids "$1")" ] || break; sleep 0.25; done; [ -z "$(pids "$1")" ] || { say "  (it did not close by itself)"; bash "$L/stop.sh" > /dev/null 2>&1; }
  for _ in $(seq 40); do pgrep -u "$(id -u)" -f "launcher/open\.sh $1" > /dev/null || break; sleep 0.25; done; rm -f "$C/stopping"
}
calm() { ! on || for _ in $(seq 40); do bash "$L/ready-state.sh" > /dev/null 2>&1 && [ "$(sed -n 4p "$C/ready")" != used ] && break; sleep 1; done; sleep 2; }
one() { # one APP NAME SECONDS-OF-NOTES(0: none) keep|shut
  local t w a=""
  t="$(up)"; setsid bash "$L/open.sh" "$1" > /dev/null 2>&1 < /dev/null &
  sleep 0.05; t="$(up)"; python3 "$HERE/files/watch.py" open "$1" "$O365_PREFIX" "$t" "$2" > "$O/$2.txt" & w=$!
  if [ "$3" != 0 ]; then
    for _ in $(seq 400); do [ -n "$(pids "$1")" ] && break; sleep 0.02; done
    echo "CLICK $t" > "$O/$2.clock"; echo "PROCESS $(up)" >> "$O/$2.clock"
    W "$HERE/files/stacks.exe" "${SVC:-OfficeClickToRun.exe}" "$3" "Z:${O//\//\\}\\$2-service.stacks" all & a=$!
    W "$HERE/files/stacks.exe" "$1.EXE" "$3" "Z:${O//\//\\}\\$2.stacks"; wait "$a"
  fi
  wait "$w"; grep -v "^DETAIL\|^ROW" "$O/$2.txt" | tee -a "$O/times.txt"; [ "$4" = keep ] || shut "$1"
}
say "About 3 minutes. The apps open and close by themselves. Do not touch anything until the end."
say "[0%] PowerPoint as it is today"; calm; one POWERPNT ppt-before 0 shut
say "[20%] PowerPoint with the correction"; halt; cp "$F" "$K" && cp "$HERE/files/win32u.so" "$F.new" && chmod --reference="$K" "$F.new" && mv -f "$F.new" "$F"; begin
calm; one POWERPNT ppt-after-1 0 shut
say "[38%] again"; calm; one POWERPNT ppt-after-2 0 shut
say "[55%] Word, noting where the service works"; calm; one WINWORD word 5 keep
say "[70%] Excel, with Word still open"; sleep 2; one EXCEL excel-second 5 shut; shut WINWORD
say "[85%] PowerPoint with the correction, noting where it waits"; calm; one POWERPNT ppt-after-3 9 shut
say "[95%] putting the file of Soda back"; back; [ "$(sum "$F")" = "$OLDSUM" ] && say "  done" || say "  [warning] the file is not the one of before"
basename "$O365_RUNNER" > "$O/soda.txt"
python3 - "$O" "$D/palette.zip" <<'P'
import os, sys, zipfile
with zipfile.ZipFile(sys.argv[2], "w", zipfile.ZIP_DEFLATED) as z:
    for n in sorted(os.listdir(sys.argv[1])): z.write(os.path.join(sys.argv[1], n), n)
print("[100%%] done. The result is in %s (%d KB)" % (sys.argv[2], os.path.getsize(sys.argv[2]) // 1024 + 1))
P
rm -f "$O"/*; rmdir "$O"
