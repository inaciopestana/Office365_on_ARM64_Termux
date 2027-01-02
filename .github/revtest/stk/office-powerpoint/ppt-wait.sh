#!/usr/bin/env bash
# Where does PowerPoint wait while it opens? About 2 minutes. Nothing is changed. The result has times and names of functions' places, no documents.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ENVF="$HOME/.config/office365/environment.sh"
[ "$(id -u)" != 0 ] || { echo "[stop] run it as your own user, not as root"; exit 1; }
[ -f "$ENVF" ] || { echo "[stop] Office 365 was not found ($ENVF)"; exit 1; }
. "$ENVF"; export DISPLAY="${DISPLAY:-:0}"; C="$HOME/.cache/office365"; L="$O365_DIR/launcher"
pids() { local p; for p in $(pgrep -f '(WINWORD|EXCEL|POWERPNT|OUTLOOK|ONENOTE|MSACCESS|MSPUB)\.EXE'); do { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -xF "WINEPREFIX=$O365_PREFIX" > /dev/null && echo "$p"; done; }
[ -z "$(pids)" ] || { echo "[stop] save and close Word, Excel and PowerPoint first"; exit 1; }
O="$(mktemp -d)"; D="${OUT:-/mnt/sdcard/Download}"; [ -w "$D" ] || D="$HOME"
say() { printf '%s\n' "$*" | tee -a "$O/times.txt"; }
up() { cut -d" " -f1 /proc/uptime; }
W() { WINEPREFIX="$O365_PREFIX" WINEDEBUG=-all FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu" timeout 60 "$O365_RUNNER/bin/wine" "$@" > /dev/null 2>&1; }
finish() { rm -f "$C/stopping"; }
trap finish EXIT; trap 'exit 130' INT TERM
shut() { # closes the app normally; nothing was typed in it
  : > "$C/stopping"; W taskkill /IM "$1.EXE"; for _ in $(seq 60); do [ -n "$(pids)" ] || break; sleep 0.25; done; [ -z "$(pids)" ] || { say "  (it did not close by itself)"; bash "$L/stop.sh" > /dev/null 2>&1; }
  for _ in $(seq 40); do pgrep -u "$(id -u)" -f "launcher/open\.sh $1" > /dev/null || break; sleep 0.25; done; rm -f "$C/stopping"
}
one() { # one APP NAME SECONDS
  local t
  # Wine ready beforehand, when this installation has that
  if [ -f "$L/ready-state.sh" ] && [ ! -e "$HOME/.config/office365/ready-off" ]; then for _ in $(seq 30); do bash "$L/ready-state.sh" > /dev/null 2>&1 && [ "$(sed -n 4p "$C/ready")" != used ] && break; sleep 1; done; fi
  sleep 2; t="$(up)"; setsid bash "$L/open.sh" "$1" > /dev/null 2>&1 < /dev/null &
  sleep 0.05; t="$(up)"; python3 "$HERE/files/watch.py" open "$1" "$O365_PREFIX" "$t" "$2" > "$O/$2.txt" &
  local w=$!
  for _ in $(seq 400); do [ -n "$(pids)" ] && break; sleep 0.02; done
  echo "CLICK $t" > "$O/$2.clock"; echo "PROCESS $(up)" >> "$O/$2.clock"
  [ "$4" = no ] || W "$HERE/files/stacks.exe" "$1.EXE" "$3" "Z:${O//\//\\}\\$2.stacks"
  wait "$w"; grep -v "^DETAIL\|^ROW" "$O/$2.txt" | tee -a "$O/times.txt"; shut "$1"
}
say "About 2 minutes. PowerPoint, Word and Excel open and close by themselves. Do not touch anything until the end."
say "[0%] PowerPoint, only the times"; one POWERPNT ppt-plain 12 no
say "[20%] PowerPoint, noting where it waits"; one POWERPNT ppt-1 11 yes
say "[40%] again"; one POWERPNT ppt-2 11 yes
say "[60%] Word"; one WINWORD word 8 yes
say "[80%] Excel"; one EXCEL excel 8 yes
basename "$O365_RUNNER" > "$O/soda.txt"; ls -la "$O365_PREFIX/drive_c/Program Files/Microsoft Office/root/Office16/PPCORE.DLL" | awk '{print $5}' >> "$O/soda.txt"
python3 - "$O" "$D/ppt-wait.zip" <<'P'
import os, sys, zipfile
with zipfile.ZipFile(sys.argv[2], "w", zipfile.ZIP_DEFLATED) as z:
    for n in sorted(os.listdir(sys.argv[1])): z.write(os.path.join(sys.argv[1], n), n)
print("[100%%] done. The result is in %s (%d KB)" % (sys.argv[2], os.path.getsize(sys.argv[2]) // 1024 + 1))
P
rm -f "$O"/*; rmdir "$O"
