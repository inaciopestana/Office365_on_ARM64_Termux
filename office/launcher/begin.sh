#!/usr/bin/env bash
# Prepares the Office environment and calls the watchdog. Usage: begin.sh [WINWORD|EXCEL|POWERPNT]
#   begin.sh --ready    the same, without opening an app: Wine stays running for the next one (called by ready.sh)
. "${OFFICE365_CONF:-$HOME/.config/office365/environment.sh}" || { echo "[error] the configuration is missing; run: office365 install" >&2; exit 1; }
APP="${1:-WINWORD}"; HERE="$O365_DIR/launcher"
# IDENTITY_MSA_TICKET: personal account in the older Office. GALLIUM_THREAD and WINE_UI_SERIAL: avoid the black screen (docs/05).
export IDENTITY_MSA_TICKET=1 GALLIUM_THREAD="${GALLIUM_THREAD:-0}" WINE_UI_SERIAL="${WINE_UI_SERIAL:-1}"
# without this, name lookups (IPv4 and IPv6 together) took 10 s in the Android chroot
export RES_OPTIONS="single-request-reopen timeout:1 attempts:4"
# the server that gives Office its list of addresses: names.py finds one that answers, names.so gives it to Office (docs/11)
export OFFICE365_NAMES="$HOME/.cache/office365/names"
python3 "$HERE/names.py" 20 >/dev/null 2>&1 &
# "Open" and "Save As" are a window of Ubuntu (docs/11). To have the one of Wine again: office365 file-window wine
unset WINE_FILE_DIALOG
[ ! -x "$O365_DIR/data/file-dialog" ] || [ -e "$HOME/.config/office365/file-window-wine" ] || export WINE_FILE_DIALOG="$O365_DIR/data/file-dialog"
# Soda gives every window the class "steam_proton"; with this, steam_app_office365-winword and so on: each app gets its own icon in the taskbar
[ "$APP" = --ready ] || export SteamAppId="office365-${APP,,}"
export LC_ALL="$O365_LOCALE" LANG="$O365_LOCALE" LANGUAGE="$O365_LANGUAGE"
var() { tr '\0' '\n' < "/proc/$1/environ" 2>/dev/null | sed -n "s/^$2=//p" | head -n1; }
for pid in $(pgrep -f '(WINWORD|EXCEL|POWERPNT|OUTLOOK|ONENOTE|MSACCESS|MSPUB)\.EXE'); do
  [ "$(var "$pid" WINEPREFIX)" = "$O365_PREFIX" ] || continue
  S="$(var "$pid" SODA_IDENTITY_BRIDGE_SOCKET)"
  [ "$APP" != --ready ] || exit 0
  if [ -n "$S" ]; then
    # an app is already open in this prefix: open the other one beside it, without closing anything (the open document would be lost)
    bash "$HERE/launch.sh" --bridge "$S" || true
    export WINEPREFIX="$O365_PREFIX" SODA_IDENTITY_BRIDGE_SOCKET="$S" WINEDEBUG="${WINEDEBUG:--all}" WINEDLLOVERRIDES="winemenubuilder=d"
    export FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu" DISPLAY="${DISPLAY:-:0}"
    mapfile -t FILES < <(printf %s "${OFFICE_FILES:-}"); unset OFFICE_FILES
    [ ! -f "$O365_DIR/data/names.so" ] || export LD_PRELOAD="$O365_DIR/data/names.so${LD_PRELOAD:+:$LD_PRELOAD}"
    # animations: the list of experiments that this app downloaded the last time (see below), only if it is not open
    open_now=0; for q in $(pgrep -f "$APP\\.EXE"); do [ "$(var "$q" WINEPREFIX)" != "$O365_PREFIX" ] || open_now=1; done
    R="$(mktemp --suffix=.reg)"
    [ "$open_now" = 1 ] || python3 "$HERE/experiments.py" "$O365_PREFIX/user.reg" "$APP" > "$R"
    [ ! -s "$R" ] || timeout 15 "$O365_RUNNER/bin/wine" reg import "Z:${R//\//\\}" >/dev/null 2>&1 || true
    # light or dark, like the desktop (see below), only if it changed since the other app opened
    python3 "$HERE/theme.py" "$O365_PREFIX/user.reg" running > "$R"
    [ ! -s "$R" ] || timeout 15 "$O365_RUNNER/bin/wine" reg import "Z:${R//\//\\}" >/dev/null 2>&1 || true
    rm -f "$R"
    exec "$O365_RUNNER/bin/wine" "C:\\Program Files\\Microsoft Office\\root\\Office16\\$APP.EXE" "${FILES[@]}"
  fi
done
MARK="$HOME/.cache/office365/ready"; unset OFFICE365_READY; rm -f "$HOME/.cache/office365/stopped"
if [ "$APP" != --ready ] && [ "${OFFICE365_ATTEMPT:-1}" = 1 ] && S="$(bash "$HERE/ready-state.sh" 2>/dev/null)"; then
  # ready.sh left a new Wine running, with the bridge and the services of Office: only the app is missing
  export OFFICE365_READY="$S" WINEPREFIX="$O365_PREFIX"
  R="$(mktemp --suffix=.reg)"
  # an app was already opened in this Wine and closed a moment ago: its list of experiments goes away (see below)
  if [ "$(sed -n 4p "$MARK")" = used ]; then
    printf 'Windows Registry Editor Version 5.00\r\n\r\n' > "$R"
    for k in Configs Ecs Tas; do printf '[-HKEY_CURRENT_USER\\Software\\Microsoft\\Office\\16.0\\Common\\Experiment%s]\r\n' "$k" >> "$R"; done
  else echo used >> "$MARK"; fi
  add() { [ ! -s "$R" ] || WINEDEBUG=-all FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu" \
    SODA_IDENTITY_BRIDGE_SOCKET="$S" timeout 15 "$O365_RUNNER/bin/wine" reg import "Z:${R//\//\\}" >/dev/null 2>&1 || true; }
  add; python3 "$HERE/theme.py" "$O365_PREFIX/user.reg" running > "$R"; add
  rm -f "$R"
  exec python3 "$HERE/watchdog.py" "$APP"
fi
OLD="$(sed -n 1p "$MARK" 2>/dev/null)"; rm -f "$MARK"
bash "$HERE/launch.sh" --stop >/dev/null
# animations: Office downloads a list of experiments that turns them off the next time it opens; here the list is forgotten
bash "$HERE/stop.sh" >/dev/null 2>&1
[ -z "$OLD" ] || ! grep -qa 'ready\.exe' "/proc/$OLD/cmdline" 2>/dev/null || kill "$OLD"      # only if its Wine had died before it
python3 "$HERE/experiments.py" "$O365_PREFIX/user.reg"
# Office with the theme "Use system setting" asks Windows whether it is dark: the answer is the theme of the desktop now
python3 "$HERE/theme.py" "$O365_PREFIX/user.reg"
[ "$APP" != --ready ] || exec bash "$HERE/launch.sh" --ready
exec python3 "$HERE/watchdog.py" "$APP"
