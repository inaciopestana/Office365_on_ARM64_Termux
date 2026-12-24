#!/usr/bin/env bash
# Prepara o ambiente do Office e chama o vigia. Uso: iniciar.sh [WINWORD|EXCEL|POWERPNT]
. "${OFFICE365_CONF:-$HOME/.config/office365/ambiente.sh}" || { echo "[erro] falta a configuracao; rode: office365 instalar" >&2; exit 1; }
APP="${1:-WINWORD}"; AQUI="$O365_PASTA/lancador"
# IDENTITY_MSA_TICKET: conta pessoal no Office antigo. GALLIUM_THREAD e WINE_UI_SERIAL: evitam a tela preta (docs/05).
export IDENTITY_MSA_TICKET=1 GALLIUM_THREAD="${GALLIUM_THREAD:-0}" WINE_UI_SERIAL="${WINE_UI_SERIAL:-1}"
# sem isto as consultas de nome (IPv4 e IPv6 juntas) demoravam 10 s no chroot do Android
export RES_OPTIONS="single-request-reopen timeout:1 attempts:4"
export LC_ALL="$O365_LOCALE" LANG="$O365_LOCALE" LANGUAGE="$O365_LANGUAGE"
var() { tr '\0' '\n' < "/proc/$1/environ" 2>/dev/null | sed -n "s/^$2=//p" | head -n1; }
for pid in $(pgrep -f '(WINWORD|EXCEL|POWERPNT)\.EXE'); do
  [ "$(var "$pid" WINEPREFIX)" = "$O365_PREFIXO" ] || continue
  S="$(var "$pid" SODA_IDENTITY_BRIDGE_SOCKET)"
  if [ -n "$S" ]; then
    # ja ha um app aberto neste prefixo: abre o outro ao lado, sem encerrar nada (o documento aberto se perderia)
    bash "$AQUI/lancar.sh" --ponte "$S" || true
    export WINEPREFIX="$O365_PREFIXO" SODA_IDENTITY_BRIDGE_SOCKET="$S" WINEDEBUG="${WINEDEBUG:--all}" WINEDLLOVERRIDES="winemenubuilder=d"
    export FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu" DISPLAY="${DISPLAY:-:0}"
    mapfile -t ARQS < <(printf %s "${OFFICE_ARQUIVOS:-}"); unset OFFICE_ARQUIVOS
    exec "$O365_RUNNER/bin/wine" "C:\\Program Files\\Microsoft Office\\root\\Office16\\$APP.EXE" "${ARQS[@]}"
  fi
done
bash "$AQUI/lancar.sh" --parar >/dev/null
# animacoes: o Office baixa uma lista de experimentos que as desliga na abertura seguinte; aqui ela e esquecida
bash "$AQUI/parar.sh" >/dev/null 2>&1
python3 "$AQUI/experimentos.py" "$O365_PREFIXO/user.reg"
exec python3 "$AQUI/vigia.py" "$APP"
