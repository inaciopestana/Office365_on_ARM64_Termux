#!/usr/bin/env bash
# Word, Excel and PowerPoint before and after the next corrections, with the corrected files only during the test. About 4 minutes.
# The result has only times and places in programs, no documents.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ENVF="$HOME/.config/office365/environment.sh"
[ "$(id -u)" != 0 ] || { echo "[stop] run it as your own user, not as root"; exit 1; }
[ -f "$ENVF" ] || { echo "[stop] Office 365 was not found ($ENVF)"; exit 1; }
. "$ENVF"; export DISPLAY="${DISPLAY:-:0}"; C="$HOME/.cache/office365"; L="$O365_DIR/launcher"; SVC="${SVC:-OfficeClickToRun.exe}"
case "$(basename "$O365_RUNNER")" in ${ALSO:-none}|soda-11.0-39-experimental-2ebae7b-aarch64|soda-11.0-39-experimental-37401e0-aarch64) ;; *) echo "[stop] this test is for the Soda r9 or r10, and the one in use is another ($(basename "$O365_RUNNER")). Nothing was changed."; exit 1 ;; esac
pids() { local p; for p in $(pgrep -f "(${1:-WINWORD|EXCEL|POWERPNT|OUTLOOK|ONENOTE|MSACCESS|MSPUB})\.EXE"); do { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -xF "WINEPREFIX=$O365_PREFIX" > /dev/null && echo "$p"; done; }
[ -z "$(pids)" ] || { echo "[stop] save and close Word, Excel and PowerPoint first"; exit 1; }
[ ! -e "$HOME/.config/office365/ready-off" ] && [ -f "$L/ready-state.sh" ] || { echo "[stop] this test needs the option \"keep Office ready\" on (office365 ready on)"; exit 1; }
OFF="$O365_PREFIX/drive_c/Program Files/Microsoft Office/root/Office16"; ASK="$OFF/office365-ask.exe"; WL="$O365_RUNNER/lib/wine"; K="$O365_RUNNER/before-opening-test"
FILES="aarch64-windows/kernelbase.dll aarch64-windows/ntdll.dll aarch64-windows/d2d1.dll aarch64-unix/ntdll.so aarch64-unix/win32u.so"
O="$(mktemp -d)"; D="${OUT:-/mnt/sdcard/Download}"; [ -w "$D" ] || D="$HOME"
say() { printf '%s\n' "$*" | tee -a "$O/times.txt"; }
up() { cut -d" " -f1 /proc/uptime; }
win() { printf 'Z:%s' "${1//\//\\}"; }
W() { WINEPREFIX="$O365_PREFIX" WINEDEBUG=-all FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu" timeout -k 3 "${LIMIT:-60}" "$O365_RUNNER/bin/wine" "$@" > /dev/null 2>&1; }
halt() { bash "$L/ready.sh" end > /dev/null 2>&1; bash "$L/stop.sh" > /dev/null 2>&1; }
restore() { local f; for f in $FILES; do [ ! -f "$K/$f" ] || mv -f "$K/$f" "$WL/$f"; done; rmdir "$K/aarch64-windows" "$K/aarch64-unix" "$K" 2>/dev/null; }
back() { rm -f "$C/stopping"; [ ! -f "$ASK" ] || rm -f "$ASK"; if [ -d "$K" ]; then halt; restore; bash "$L/ready.sh" now > /dev/null 2>&1; fi; }
trap back EXIT; trap 'exit 130' INT TERM HUP
if [ -d "$K" ]; then halt; restore; fi      # a test that was interrupted by force
corrected() { # the corrected files take the place of the ones of Soda, which are kept beside
  local f; halt; mkdir -p "$K/aarch64-windows" "$K/aarch64-unix"
  for f in $FILES; do cp -p "$WL/$f" "$K/$f.new" && mv "$K/$f.new" "$K/$f" && cp "$HERE/files/$(basename "$f")" "$WL/$f.new" && chmod --reference="$K/$f" "$WL/$f.new" && mv -f "$WL/$f.new" "$WL/$f" || { say "[stop] the files could not be changed"; exit 1; }; done
  bash "$L/ready.sh" now > /dev/null 2>&1
}
shut() { # closes an app normally; nothing was typed in it
  : > "$C/stopping"; W taskkill /IM "$1.EXE"; for _ in $(seq 60); do [ -n "$(pids "$1")" ] || break; sleep 0.25; done; [ -z "$(pids "$1")" ] || { say "  (it did not close by itself)"; bash "$L/stop.sh" > /dev/null 2>&1; }
  for _ in $(seq 40); do pgrep -u "$(id -u)" -f "launcher/open\.sh $1" > /dev/null || break; sleep 0.25; done; rm -f "$C/stopping"
}
calm() { local i; for i in $(seq 60); do bash "$L/ready-state.sh" > /dev/null 2>&1 && [ "$(sed -n 4p "$C/ready")" != used ] && break; [ $((i % 15)) != 0 ] || bash "$L/ready.sh" now > /dev/null 2>&1; sleep 1; done; sleep 3; }
mem() { local p; for p in $(pgrep -f "$SVC"); do { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -xF "WINEPREFIX=$O365_PREFIX" > /dev/null && say "  memory of the service $1: $(awk '/^Pss:/ {print int($2/1024) " MB"}' "/proc/$p/smaps_rollup" 2>/dev/null)"; done; }
one() { # one APP NAME
  local t w a
  t="$(up)"; setsid bash "$L/open.sh" "$1" > /dev/null 2>&1 < /dev/null &
  sleep 0.05; t="$(up)"; python3 "$HERE/files/watch.py" open "$1" "$O365_PREFIX" "$t" "$2" > "$O/$2.txt" & w=$!
  for _ in $(seq 400); do [ -n "$(pids "$1")" ] && break; sleep 0.02; done
  W "$HERE/files/stacks.exe" "$1.EXE" 6 "$(win "$O/$2.stacks")" & a=$!
  wait "$w"; wait "$a"; grep -v "^DETAIL\|^ROW" "$O/$2.txt" | tee -a "$O/times.txt"; shut "$1"
}
say "About 4 minutes. The apps open and close by themselves. Do not touch anything until the end."
ls "$OFF" | grep -i '\.exe$' > "$O/programs.txt"
say "[0%] Word as it is today"; calm; one WINWORD 1-word-today
say "[14%] Word with the corrected files"; corrected; calm; one WINWORD 2-word-corrected
say "[28%] asking the service before, from the folder of Office"; calm; mem before; cp "$HERE/files/ask.exe" "$ASK"; s=$SECONDS; LIMIT=12 W "C:\\Program Files\\Microsoft Office\\root\\Office16\\office365-ask.exe" "C:\\Program Files\\Microsoft Office\\root\\Office16\\AppvIsvSubsystems64.dll" "$(win "$O/ask.tmp")" 0; say "  $((SECONDS - s)) s, $(sed 's/^ASK/asked the service:/' "$O/ask.tmp" 2>/dev/null)"; rm -f "$O/ask.tmp" "$ASK"; mem after; sleep 1; one WINWORD 3-word-asked
say "[45%] the same with a small program of Office"; calm; X="$(ls "$OFF" | grep -i -m1 '^wordconv\.exe$')"; s="$(up)"; if [ -n "$X" ]; then LIMIT=12 W "C:\\Program Files\\Microsoft Office\\root\\Office16\\$X"; e=$?; say "  $X: code $e, $(python3 -c "print('%.1f' % ($(up) - $s))") s"; mem after; else say "  there is no Wordconv.exe"; fi; sleep 1; one WINWORD 4-word-wordconv
say "[62%] Excel, in the same way"; calm; [ -z "$X" ] || LIMIT=12 W "C:\\Program Files\\Microsoft Office\\root\\Office16\\$X"; sleep 1; one EXCEL 5-excel
say "[78%] PowerPoint, in the same way"; calm; [ -z "$X" ] || LIMIT=12 W "C:\\Program Files\\Microsoft Office\\root\\Office16\\$X"; sleep 1; one POWERPNT 6-powerpoint
say "[95%] putting the files of Soda back"; back; [ ! -d "$K" ] && say "  done" || say "  [warning] $K is still there"
basename "$O365_RUNNER" > "$O/soda.txt"
python3 - "$O" "$D/opening.zip" <<'P'
import os, sys, zipfile
with zipfile.ZipFile(sys.argv[2], "w", zipfile.ZIP_DEFLATED) as z:
    for n in sorted(os.listdir(sys.argv[1])): z.write(os.path.join(sys.argv[1], n), n)
print("[100%%] done. The result is in %s (%d KB)" % (sys.argv[2], os.path.getsize(sys.argv[2]) // 1024 + 1))
P
rm -f "$O"/*; rmdir "$O"
