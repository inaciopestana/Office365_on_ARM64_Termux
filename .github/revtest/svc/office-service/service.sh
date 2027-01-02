#!/usr/bin/env bash
# Does Word open sooner if the service of Office was asked before? About 3 minutes. Word opens and closes by itself, nothing is changed in Office or in Soda.
# The result has only times and places in programs, no documents.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ENVF="$HOME/.config/office365/environment.sh"
[ "$(id -u)" != 0 ] || { echo "[stop] run it as your own user, not as root"; exit 1; }
[ -f "$ENVF" ] || { echo "[stop] Office 365 was not found ($ENVF)"; exit 1; }
. "$ENVF"; export DISPLAY="${DISPLAY:-:0}"; C="$HOME/.cache/office365"; L="$O365_DIR/launcher"; SVC="${SVC:-OfficeClickToRun.exe}"
pids() { local p; for p in $(pgrep -f "(${1:-WINWORD|EXCEL|POWERPNT|OUTLOOK|ONENOTE|MSACCESS|MSPUB})\.EXE"); do { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -xF "WINEPREFIX=$O365_PREFIX" > /dev/null && echo "$p"; done; }
[ -z "$(pids)" ] || { echo "[stop] save and close Word, Excel and PowerPoint first"; exit 1; }
[ ! -e "$HOME/.config/office365/ready-off" ] && [ -f "$L/ready-state.sh" ] || { echo "[stop] this test needs the option \"keep Office ready\" on (office365 ready on)"; exit 1; }
DLL="$(find "$O365_PREFIX/drive_c/Program Files/Microsoft Office/root/Office16" -maxdepth 1 -iname 'AppvIsvSubsystems64.dll' 2>/dev/null | head -1)"
[ -n "$DLL" ] || { echo "[stop] AppvIsvSubsystems64.dll was not found in Office"; exit 1; }
O="$(mktemp -d)"; D="${OUT:-/mnt/sdcard/Download}"; [ -w "$D" ] || D="$HOME"
say() { printf '%s\n' "$*" | tee -a "$O/times.txt"; }
up() { cut -d" " -f1 /proc/uptime; }
win() { printf 'Z:%s' "${1//\//\\}"; }
W() { WINEPREFIX="$O365_PREFIX" WINEDEBUG=-all FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu" timeout 90 "$O365_RUNNER/bin/wine" "$@" > /dev/null 2>&1; }
trap 'rm -f "$C/stopping"' EXIT; trap 'exit 130' INT TERM HUP
shut() { # closes an app normally; nothing was typed in it
  : > "$C/stopping"; W taskkill /IM "$1.EXE"; for _ in $(seq 60); do [ -n "$(pids "$1")" ] || break; sleep 0.25; done; [ -z "$(pids "$1")" ] || { say "  (it did not close by itself)"; bash "$L/stop.sh" > /dev/null 2>&1; }
  for _ in $(seq 40); do pgrep -u "$(id -u)" -f "launcher/open\.sh $1" > /dev/null || break; sleep 0.25; done; rm -f "$C/stopping"
}
calm() { local i; for i in $(seq 60); do bash "$L/ready-state.sh" > /dev/null 2>&1 && [ "$(sed -n 4p "$C/ready")" != used ] && break; [ $((i % 15)) != 0 ] || bash "$L/ready.sh" now > /dev/null 2>&1; sleep 1; done; sleep 3; }
mem() { # memory of the service
  local p; for p in $(pgrep -f "$SVC"); do { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -xF "WINEPREFIX=$O365_PREFIX" > /dev/null && say "  memory of the service $1: $(awk '/^Pss:/ {print int($2/1024) " MB"}' "/proc/$p/smaps_rollup" 2>/dev/null)"; done; }
ask() { W "$HERE/files/ask.exe" "$(win "$DLL")" "$(win "$O/ask.tmp")" "$1"; }
told() { sed 's/^ASK/  asked the service:/' "$O/ask.tmp" 2>/dev/null | tee -a "$O/times.txt"; rm -f "$O/ask.tmp"; }
word() { # word NAME
  local t w a
  t="$(up)"; setsid bash "$L/open.sh" WINWORD > /dev/null 2>&1 < /dev/null &
  sleep 0.05; t="$(up)"; python3 "$HERE/files/watch.py" open WINWORD "$O365_PREFIX" "$t" "$1" > "$O/$1.txt" & w=$!
  for _ in $(seq 400); do [ -n "$(pids WINWORD)" ] && break; sleep 0.02; done
  W "$HERE/files/stacks.exe" WINWORD.EXE 4 "$(win "$O/$1.stacks")" & a=$!
  wait "$w"; wait "$a"; grep -v "^DETAIL\|^ROW" "$O/$1.txt" | tee -a "$O/times.txt"; shut WINWORD
}
say "About 3 minutes. Word opens and closes by itself. Do not touch anything until the end."
say "[0%] Word as it is today"; calm; word 1-today
say "[20%] asking the service before, and Word after that"; calm; mem before; ask 0; told; ask 0; told; mem after; sleep 1; word 2-asked
say "[40%] again"; calm; ask 0; told; sleep 8; word 3-asked
say "[60%] the one that asks stays open"; calm; ask 40 & A=$!; sleep 6; told; word 4-stays; wait "$A"
say "[80%] Word as it is today, again"; calm; word 5-today
bash "$L/ready.sh" closed > /dev/null 2>&1 &
python3 - "$O" "$D/service.zip" <<'P'
import os, sys, zipfile
with zipfile.ZipFile(sys.argv[2], "w", zipfile.ZIP_DEFLATED) as z:
    for n in sorted(os.listdir(sys.argv[1])): z.write(os.path.join(sys.argv[1], n), n)
print("[100%%] done. The result is in %s (%d KB)" % (sys.argv[2], os.path.getsize(sys.argv[2]) // 1024 + 1))
P
rm -f "$O"/*; rmdir "$O"
