#!/usr/bin/env bash
# How much sooner do Word, Excel and PowerPoint open if Wine is already running? About 6 minutes. The installation is not changed.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ENVF="$HOME/.config/office365/environment.sh"; T="$HOME/office-ready-trial"
[ "$(id -u)" != 0 ] || { echo "[stop] run it as your own user, not as root"; exit 1; }
[ -f "$ENVF" ] || { echo "[stop] Office 365 was not found ($ENVF)"; exit 1; }
. "$ENVF"; export DISPLAY="${DISPLAY:-:0}"; C="$HOME/.cache/office365"; NOW="$O365_DIR/launcher"; NEW="$T/office365/launcher"
pids() { local p; for p in $(pgrep -f '(WINWORD|EXCEL|POWERPNT|OUTLOOK|ONENOTE|MSACCESS|MSPUB)\.EXE'); do { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -xF "WINEPREFIX=$O365_PREFIX" > /dev/null && echo "$p"; done; }
[ -z "$(pids)" ] || { echo "[stop] save and close Word, Excel and PowerPoint first"; exit 1; }
OUT="${OUT:-/mnt/sdcard/Download/ready.txt}"; { : > "$OUT"; } 2>/dev/null || OUT="$HOME/ready.txt"; : > "$OUT" || exit 1
say() { printf '%s\n' "$*" | tee -a "$OUT"; }
# the new launcher goes to a folder of its own, with the same bridge and data as the one in use
mkdir -p "$T/office365"; for d in launcher bridge data; do rm -rf "${T:?}/office365/$d"; cp -r "$O365_DIR/$d" "$T/office365/$d" || exit 1; done
for f in office365.py runner.json fonts-ready; do [ ! -e "$O365_DIR/$f" ] || cp "$O365_DIR/$f" "$T/office365/$f"; done
cp "$HERE"/files/launcher/* "$NEW/" && cp "$HERE/files/ready.exe" "$T/office365/data/ready.exe" && chmod 755 "$NEW"/*.sh || exit 1
sed "s|^export O365_DIR=.*|export O365_DIR='$T/office365'|" "$ENVF" > "$T/environment.sh"
new() { OFFICE365_CONF="$T/environment.sh" "$@"; }
W() { WINEPREFIX="$O365_PREFIX" WINEDEBUG=-all FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu" timeout 25 "$O365_RUNNER/bin/wine" "$@" > /dev/null 2>&1; }
stop() { rm -f "$C/ready"; bash "$NOW/stop.sh" > /dev/null 2>&1; bash "$NOW/launch.sh" --stop > /dev/null 2>&1; }
finish() { stop; rm -f "$C/stopping" "$C/stopped"; }
trap finish EXIT; trap 'exit 130' INT TERM
N=0; ALL=16; step() { N=$((N+1)); say ""; say "[$(( (N-1)*100/ALL ))%] $1"; }
shut() { # closes the app normally; nothing was typed in it
  : > "$C/stopping"; W taskkill /IM "$1.EXE"; for _ in $(seq 60); do [ -n "$(pids)" ] || break; sleep 0.25; done; [ -z "$(pids)" ] || { say "  (it did not close by itself)"; bash "$NOW/stop.sh" > /dev/null 2>&1; }
  for _ in $(seq 40); do pgrep -u "$(id -u)" -f "launcher/open\.sh $1" > /dev/null || break; sleep 0.25; done; rm -f "$C/stopping"
}
prepare() { local a; rm -f "$T/ready-off"; a=$(date +%s%3N); new bash "$NEW/ready.sh" now; : > "$T/ready-off"; new bash "$NEW/ready-state.sh" > /dev/null || { say "  it did not get ready:"; tail -n 3 "$C/ready.log" | tee -a "$OUT"; return 1; }; say "  ready in $(( $(date +%s%3N) - a )) ms"; tail -n 5 "$C/ready.log" | tr '\n' ';' >> "$OUT"; echo >> "$OUT"; }
measure() { python3 "$HERE/watch.py" "$@" | tee -a "$OUT" | grep -v "^DETAIL\|^ROW"; }
today() { step "$1, as today"; stop; sleep 1; setsid bash "$NOW/open.sh" "$1" > /dev/null 2>&1 < /dev/null & measure open "$1" "$O365_PREFIX" "$(date +%s%3N)" today; shut "$1"; }
ready() { step "$1, with Wine ready"; stop; prepare || return 1; sleep "${2:-3}"; setsid env OFFICE365_CONF="$T/environment.sh" bash "$NEW/open.sh" "$1" > /dev/null 2>&1 < /dev/null & measure open "$1" "$O365_PREFIX" "$(date +%s%3N)" ready; [ "${3:-}" = stay ] || shut "$1"; }
say "About 6 minutes. Word, Excel and PowerPoint open and close by themselves. Do not touch the screen, the keyboard or the mouse until the end."
for a in WINWORD EXCEL POWERPNT; do [ -f "$O365_PREFIX/drive_c/Program Files/Microsoft Office/root/Office16/$a.EXE" ] || continue; today $a; ready $a; today $a; ready $a; done
step "what it costs while it waits (30 s)"; stop; prepare && { sleep 10; python3 "$HERE/watch.py" idle "$O365_PREFIX" 30 | tee -a "$OUT" | grep -v "^DETAIL"; }
step "Word again, right after closing it"; setsid env OFFICE365_CONF="$T/environment.sh" bash "$NEW/open.sh" WINWORD > /dev/null 2>&1 < /dev/null & measure open WINWORD "$O365_PREFIX" "$(date +%s%3N)" first; shut WINWORD
setsid env OFFICE365_CONF="$T/environment.sh" bash "$NEW/open.sh" WINWORD > /dev/null 2>&1 < /dev/null & measure open WINWORD "$O365_PREFIX" "$(date +%s%3N)" again
step "a second window, with Word open"; setsid env OFFICE365_CONF="$T/environment.sh" bash "$NEW/open.sh" WINWORD > /dev/null 2>&1 < /dev/null & measure second WINWORD "$O365_PREFIX" "$(date +%s%3N)" window; shut WINWORD
trap - EXIT; finish
say ""; say "[100%] done"; say ""
python3 - "$OUT" <<'P' | tee -a "$OUT"
import re, sys
rows = {}
for l in open(sys.argv[1], encoding="utf-8", errors="replace"):
    m = re.match(r"ROW (\w+)\|(\w+)\|([\d.]+)\|([\d.]+)\|([\d.]+)\|([\d.]+)", l)
    if m: rows.setdefault((m[1], m[2]), []).append([float(x) for x in m.groups()[2:]])
print("%-10s %-8s %13s %13s %8s %8s" % ("app", "Wine", "first window", "main window", "calm", "CPU"))
for (a, b), v in rows.items():
    print("%-10s %-8s %11.1f s %11.1f s %6.1f s %6.1f s" % (a, b, *[sum(x[i] for x in v) / len(v) for i in range(4)]))
P
echo; echo "Office is as before. The result is in $OUT"
