#!/usr/bin/env bash
# Starts the sign-in bridge (if needed) and opens an Office app. Called by begin.sh / watchdog.py.
#   launch.sh WINWORD|EXCEL|POWERPNT      opens the app
#   launch.sh --ready                     opens no app: leaves Wine and the services of Office running (ready.sh)
#   launch.sh --stop                      stops the bridge
#   launch.sh --register                  only registers the sign-in return address (ms-appx-web://)
#   launch.sh --bridge PATH               checks the bridge at that address and starts it again if it died with an app open
# Soda only talks to the Microsoft account if the Office process has SODA_IDENTITY_BRIDGE_SOCKET.
# The identity bridge comes from Bottles, by mirkobrombin and contributors (GPL-3.0): see bridge/README.md.
set -uo pipefail
. "${OFFICE365_CONF:-$HOME/.config/office365/environment.sh}" || { echo "[error] the configuration is missing; run: office365 install" >&2; exit 1; }
BRIDGE="$O365_DIR/bridge"
RUNDIR="/tmp/office365-bridge-$(id -u)"
LOG="$HOME/.cache/office365/bridge.log"
die() { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }
say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }

alive() {  # is the bridge with the saved pid still ours?
  local p; p="$(cat "$RUNDIR/bridge.pid" 2>/dev/null)" || return 1
  [ -n "$p" ] && [[ "$(tr '\0' ' ' 2>/dev/null < "/proc/$p/cmdline")" == *'bottles.backend.identity_ui --serve'* ]]
}
clean() {  # only the files this script creates in the bridge's folder
  find "${RUNDIR:?}" -maxdepth 1 -type s -name '*.sock' -delete 2>/dev/null
  find "${RUNDIR:?}" -maxdepth 1 -type f -name 'bridge.*' -delete 2>/dev/null
}

if [ "${1:-}" = "--stop" ]; then
  if alive; then kill "$(cat "$RUNDIR/bridge.pid")" 2>/dev/null; echo "bridge stopped"; else echo "the bridge was not running"; fi
  clean
  exit 0
fi

# --- 1) handler of ms-appx-web:// (the browser returns the result of the sign-in through it)
HANDLER="$HOME/.local/bin/office365-signin-callback"
ENTRY="$HOME/.local/share/applications/office365-signin-callback.desktop"
if [ -n "${OFFICE365_READY:-}" ]; then :      # ready.sh already did it
elif [ ! -x "$HANDLER" ] || [ ! -f "$ENTRY" ] || \
   [ "$(xdg-mime query default x-scheme-handler/ms-appx-web 2>/dev/null)" != "office365-signin-callback.desktop" ]; then
  mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications"
  cat > "$HANDLER" <<EOT
#!/bin/sh
export PYTHONPATH="$BRIDGE"
exec python3 -c 'import sys
from bottles.backend.identity import forward_identity_callback as f
sys.exit(0 if f(sys.argv[1]) else 1)' "\$1"
EOT
  chmod 755 "$HANDLER"
  cat > "$ENTRY" <<EOT
[Desktop Entry]
Type=Application
Name=Office 365 sign-in callback
Exec="$HANDLER" %u
NoDisplay=true
Terminal=false
MimeType=x-scheme-handler/ms-appx-web;
EOT
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
  xdg-mime default office365-signin-callback.desktop x-scheme-handler/ms-appx-web 2>/dev/null || true
fi
[ "${1:-}" != "--register" ] || exit 0

# --- 2) bridge
bring_up() {  # bring_up SOCKET_PATH
  [ ! -f "$LOG" ] || [ "$(stat -c %s "$LOG")" -lt 5000000 ] || mv -f "$LOG" "$LOG.1"
  CTX="$(printf %s "$O365_PREFIX" | sha256sum | cut -d' ' -f1)"
  PYTHONPATH="$BRIDGE" PYTHONDONTWRITEBYTECODE=1 GSK_RENDERER="${GSK_RENDERER:-gl}" GTK_A11Y=none \
    setsid python3 -m bottles.backend.identity_ui --serve --socket "$1" --context "$CTX" >> "$LOG" 2>&1 < /dev/null &
  echo $! > "$RUNDIR/bridge.pid"; echo "$1" > "$RUNDIR/bridge.path"
  for _ in $(seq 1 200); do [ -S "$1" ] && return 0; sleep 0.05; done
  die "the sign-in bridge did not start; see $LOG"
}
: "${DISPLAY:=:0}"; export DISPLAY
mkdir -p "$(dirname "$LOG")"; mkdir -p -m 700 "$RUNDIR"
if [ "${1:-}" = "--bridge" ]; then
  case "${2:-}" in "$RUNDIR"/*.sock) ;; *) die "invalid bridge address" ;; esac
  if alive; then
    [ "$(cat "$RUNDIR/bridge.path" 2>/dev/null)" = "$2" ] && [ -S "$2" ] && exit 0
    kill "$(cat "$RUNDIR/bridge.pid")" 2>/dev/null; sleep 0.5
  fi
  clean; bring_up "$2"; exit 0
fi

APP="${1:-WINWORD}"
W="$O365_RUNNER/bin/wine"
[ -x "$W" ] || die "runner not found: $O365_RUNNER"
[ "$APP" = --ready ] || [ -f "$O365_PREFIX/drive_c/Program Files/Microsoft Office/root/Office16/$APP.EXE" ] || die "$APP.EXE not found in $O365_PREFIX"
if [ -n "${OFFICE365_READY:-}" ]; then
  SOCK="$OFFICE365_READY"
  { alive && [ "$(cat "$RUNDIR/bridge.path" 2>/dev/null)" = "$SOCK" ] && [ -S "$SOCK" ]; } || bash "$0" --bridge "$SOCK" || exit 1
elif alive && [ -S "$(cat "$RUNDIR/bridge.path" 2>/dev/null)" ]; then
  SOCK="$(cat "$RUNDIR/bridge.path")"
else
  clean
  SOCK="$RUNDIR/$(python3 -c 'import secrets; print(secrets.token_hex(16))').sock"
  bring_up "$SOCK"
fi

# --- 3) the app. The wineserver is restarted so that the Office services get the new environment.
export WINEPREFIX="$O365_PREFIX" WINEDEBUG="${WINEDEBUG:--all}" SODA_IDENTITY_BRIDGE_SOCKET="$SOCK" WINEDLLOVERRIDES="winemenubuilder=d"
export FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu"
[ -n "${OFFICE365_READY:-}" ] || "$O365_RUNNER/bin/wineserver" -k 2>/dev/null || true
# Another Soda since the last opening: Wine brings its Windows folder up to date before anything runs in it. Here, without mscoree, so that it does not try
# to install Mono (.NET): Office does not use it, and on the author's tablet that kept one processor core busy and never ended.
STAMP="$(tr -d '\r\n' < "$O365_PREFIX/.update-timestamp" 2>/dev/null)"
if [ -z "${OFFICE365_READY:-}" ] && [ "$STAMP" != disable ] && [ "$STAMP" != "$(stat -c %Y "$O365_RUNNER/share/wine/wine.inf" 2>/dev/null)" ]; then
  say "Bringing the Windows folder up to date for this Soda (only the first time, about a minute)"
  WINEDLLOVERRIDES="winemenubuilder=d;mscoree=d" timeout 300 "$W" cmd /c exit >/dev/null 2>&1 || true
  "$O365_RUNNER/bin/wineserver" -k 2>/dev/null || true
fi
T="$O365_PREFIX/drive_c/ProgramData/Microsoft/Office/ClickToRunPackageLocker"
[ ! -e "$T" ] || chmod 0770 "$T"
ask() {  # the first question of an app to the service of Office takes more than a second: it is asked now (docs/11). Nothing waits for it
  local d="$O365_PREFIX/drive_c/Program Files/Microsoft Office/root/Office16" a=office365-ask.exe       # the service only answers to programs of this folder
  [ -d "$d" ] && [ -f "$O365_DIR/data/ask.exe" ] || return
  cmp -s "$O365_DIR/data/ask.exe" "$d/$a" || { cp "$O365_DIR/data/ask.exe" "$d/$a.new" && mv -f "$d/$a.new" "$d/$a"; } || return
  timeout -k 2 20 "$W" "C:\\Program Files\\Microsoft Office\\root\\Office16\\$a"
}
if [ "$APP" = --ready ]; then
  OUT="$HOME/.cache/office365/ready.out"; : > "$OUT"
  [ ! -f "$O365_DIR/data/names.so" ] || export LD_PRELOAD="$O365_DIR/data/names.so${LD_PRELOAD:+:$LD_PRELOAD}"
  setsid "$W" "$O365_DIR/data/ready.exe" > "$OUT" 2>/dev/null < /dev/null &
  PID=$!
  for _ in $(seq 600); do
    if grep -q '^ready' "$OUT"; then
      printf '%s\n%s\n%s\n' "$PID" "$SOCK" "$(bash "$O365_DIR/launcher/ready-state.sh" --what)" > "$HOME/.cache/office365/ready"
      tr -d '\r' < "$OUT"; ask < /dev/null > /dev/null 2>&1 &
      exit 0
    fi
    kill -0 "$PID" 2>/dev/null || die "ready.exe ended by itself"
    sleep 0.1
  done
  die "ready.exe did not answer"
fi
mapfile -t FILES < <(printf %s "${OFFICE_FILES:-}"); unset OFFICE_FILES
say "Opening $APP"
[ ! -f "$O365_DIR/data/names.so" ] || export LD_PRELOAD="$O365_DIR/data/names.so${LD_PRELOAD:+:$LD_PRELOAD}"   # docs/11, the first opening
exec "$W" "C:\\Program Files\\Microsoft Office\\root\\Office16\\$APP.EXE" "${FILES[@]}"
