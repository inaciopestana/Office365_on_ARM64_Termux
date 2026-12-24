#!/usr/bin/env bash
# Opens files of this computer in Office. usage: open-file.sh WINWORD|EXCEL|POWERPNT file...
. "${OFFICE365_CONF:-$HOME/.config/office365/environment.sh}" || exit 1
APP="$1"; shift
fail() {
  if command -v zenity >/dev/null; then zenity --error --title="Office 365" --no-markup --text="$1" 2>/dev/null
  elif command -v notify-send >/dev/null; then notify-send -i dialog-error "Office 365" "$1"
  elif command -v xmessage >/dev/null; then xmessage "$1"; fi
  echo "$1" >&2; exit 1
}
OFFICE_FILES=""
for f in "$@"; do
  p="$(realpath -s -- "$f")"
  [ -f "$p" ] || fail "File not found: $f"
  case "$p" in *[:\*\?\"\<\>\|\\]*|*$'\n'*) fail "The name or the folder has a character that Office does not accept ( : * ? \" < > | \\ ). Rename it and try again: $p" ;; esac
  # a file of the OneDrive folder is opened from the cloud, like in Windows: AutoSave and versions (docs/13)
  if command -v onedrive-folder >/dev/null && u="$(onedrive-folder url "$p" 2>/dev/null)" && [ -n "$u" ]; then
    OFFICE_FILES+="$u"$'\n'
  else
    OFFICE_FILES+="Z:${p//\//\\}"$'\n'
  fi
done
export OFFICE_FILES
exec bash "$O365_DIR/launcher/open.sh" "$APP"
