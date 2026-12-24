#!/usr/bin/env bash
# Abre arquivos do computador no Office. uso: arquivo.sh WINWORD|EXCEL|POWERPNT arquivo...
. "${OFFICE365_CONF:-$HOME/.config/office365/ambiente.sh}" || exit 1
APP="$1"; shift
erro() {
  if command -v zenity >/dev/null; then zenity --error --title="Office 365" --no-markup --text="$1" 2>/dev/null
  elif command -v notify-send >/dev/null; then notify-send -i dialog-error "Office 365" "$1"
  elif command -v xmessage >/dev/null; then xmessage "$1"; fi
  echo "$1" >&2; exit 1
}
OFFICE_ARQUIVOS=""
for f in "$@"; do
  p="$(realpath -s -- "$f")"
  [ -f "$p" ] || erro "Nao achei o arquivo: $f"
  case "$p" in *[:\*\?\"\<\>\|\\]*|*$'\n'*) erro "O nome ou a pasta tem um caractere que o Office nao aceita ( : * ? \" < > | \\ ). Renomeie e tente de novo: $p" ;; esac
  OFFICE_ARQUIVOS+="Z:${p//\//\\}"$'\n'
done
export OFFICE_ARQUIVOS
exec bash "$O365_PASTA/lancador/abrir.sh" "$APP"
