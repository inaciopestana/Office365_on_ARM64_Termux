#!/usr/bin/env bash
# Usado pelo menu e pelos arquivos: abre o app um de cada vez e mostra erros numa janela.
# uso: abrir.sh WINWORD|EXCEL|POWERPNT
. "${OFFICE365_CONF:-$HOME/.config/office365/ambiente.sh}" || exit 1
APP="${1:-WINWORD}"; D="$HOME/.cache/office365"; L="$D/menu-$APP.log"
mkdir -p "$D"
aberto() {
  local p
  for p in $(pgrep -f "$APP\.EXE"); do
    tr '\0' '\n' < "/proc/$p/environ" 2>/dev/null | grep -qxF "WINEPREFIX=$O365_PREFIXO" && return 0
  done
  return 1
}
# um de cada vez: abrir dois juntos faria a partida do segundo derrubar a do primeiro
exec 9> "$D/menu.trava"
flock -w 90 9
bash "$O365_PASTA/lancador/iniciar.sh" "$APP" > "$L" 2>&1 9>&- &
pid=$!
for _ in $(seq 120); do
  kill -0 "$pid" 2>/dev/null || break
  aberto && break
  sleep 0.5
done
exec 9>&-
wait "$pid"
M="$(grep -a -E '^o [A-Z]+ caiu ao abrir [0-9]+ vezes|\[erro\]' "$L" | tail -n 1 | sed 's/\x1b\[[0-9;]*m//g')"
[ -n "$M" ] || exit 0
echo "$M" >&2
if command -v zenity >/dev/null; then zenity --error --title="Office 365" --no-markup --text="$M" 2>/dev/null
elif command -v notify-send >/dev/null; then notify-send -i dialog-error "Office 365" "$M"
elif command -v xmessage >/dev/null; then xmessage "$M"; fi
exit 1
