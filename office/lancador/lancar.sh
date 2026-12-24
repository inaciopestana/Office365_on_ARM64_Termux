#!/usr/bin/env bash
# Sobe a ponte de login (se preciso) e abre um app do Office. Quem chama e o iniciar.sh / vigia.py.
#   lancar.sh WINWORD|EXCEL|POWERPNT      abre o app
#   lancar.sh --parar                     encerra a ponte
#   lancar.sh --registrar                 so registra o endereco de volta do login (ms-appx-web://)
#   lancar.sh --ponte CAMINHO             confere a ponte desse endereco e a sobe de novo se ela caiu com um app aberto
# O Soda so fala com a conta Microsoft se o processo do Office tiver SODA_IDENTITY_BRIDGE_SOCKET.
# A ponte (identity bridge) e do Bottles, de mirkobrombin e colaboradores (GPL-3.0): veja ponte/README.md.
set -uo pipefail
. "${OFFICE365_CONF:-$HOME/.config/office365/ambiente.sh}" || { echo "[erro] falta a configuracao; rode: office365 instalar" >&2; exit 1; }
PONTE="$O365_PASTA/ponte"
RUNDIR="/tmp/office365-ponte-$(id -u)"
LOG="$HOME/.cache/office365/ponte.log"
die() { printf '\033[1;31m[erro]\033[0m %s\n' "$*" >&2; exit 1; }
say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }

viva() {  # a ponte do pid gravado ainda e a nossa?
  local p; p="$(cat "$RUNDIR/ponte.pid" 2>/dev/null)" || return 1
  [ -n "$p" ] && [[ "$(tr '\0' ' ' 2>/dev/null < "/proc/$p/cmdline")" == *'bottles.backend.identity_ui --serve'* ]]
}
limpa() {  # so os arquivos que este script cria na pasta da ponte
  find "${RUNDIR:?}" -maxdepth 1 -type s -name '*.sock' -delete 2>/dev/null
  find "${RUNDIR:?}" -maxdepth 1 -type f -name 'ponte.*' -delete 2>/dev/null
}

if [ "${1:-}" = "--parar" ]; then
  if viva; then kill "$(cat "$RUNDIR/ponte.pid")" 2>/dev/null; echo "ponte encerrada"; else echo "ponte nao estava rodando"; fi
  limpa
  exit 0
fi

# --- 1) tratador de ms-appx-web:// (o navegador devolve por ele o resultado do login)
TRATADOR="$HOME/.local/bin/office365-retorno-login"
ATALHO="$HOME/.local/share/applications/office365-retorno-login.desktop"
if [ ! -x "$TRATADOR" ] || [ ! -f "$ATALHO" ] || \
   [ "$(xdg-mime query default x-scheme-handler/ms-appx-web 2>/dev/null)" != "office365-retorno-login.desktop" ]; then
  mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications"
  cat > "$TRATADOR" <<EOT
#!/bin/sh
export PYTHONPATH="$PONTE"
exec python3 -c 'import sys
from bottles.backend.identity import forward_identity_callback as f
sys.exit(0 if f(sys.argv[1]) else 1)' "\$1"
EOT
  chmod 755 "$TRATADOR"
  cat > "$ATALHO" <<EOT
[Desktop Entry]
Type=Application
Name=Office 365 sign-in callback
Exec="$TRATADOR" %u
NoDisplay=true
Terminal=false
MimeType=x-scheme-handler/ms-appx-web;
EOT
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
  xdg-mime default office365-retorno-login.desktop x-scheme-handler/ms-appx-web 2>/dev/null || true
fi
[ "${1:-}" != "--registrar" ] || exit 0

# --- 2) ponte
sobe() {  # sobe CAMINHO_DO_SOCKET
  [ ! -f "$LOG" ] || [ "$(stat -c %s "$LOG")" -lt 5000000 ] || mv -f "$LOG" "$LOG.1"
  CTX="$(printf %s "$O365_PREFIXO" | sha256sum | cut -d' ' -f1)"
  PYTHONPATH="$PONTE" PYTHONDONTWRITEBYTECODE=1 GSK_RENDERER="${GSK_RENDERER:-gl}" GTK_A11Y=none \
    setsid python3 -m bottles.backend.identity_ui --serve --socket "$1" --context "$CTX" >> "$LOG" 2>&1 < /dev/null &
  echo $! > "$RUNDIR/ponte.pid"; echo "$1" > "$RUNDIR/ponte.caminho"
  for _ in $(seq 1 100); do [ -S "$1" ] && return 0; sleep 0.1; done
  die "a ponte de login nao subiu; veja $LOG"
}
: "${DISPLAY:=:0}"; export DISPLAY
mkdir -p "$(dirname "$LOG")"; mkdir -p -m 700 "$RUNDIR"
if [ "${1:-}" = "--ponte" ]; then
  case "${2:-}" in "$RUNDIR"/*.sock) ;; *) die "endereco de ponte invalido" ;; esac
  if viva; then
    [ "$(cat "$RUNDIR/ponte.caminho" 2>/dev/null)" = "$2" ] && [ -S "$2" ] && exit 0
    kill "$(cat "$RUNDIR/ponte.pid")" 2>/dev/null; sleep 0.5
  fi
  limpa; sobe "$2"; exit 0
fi

APP="${1:-WINWORD}"
W="$O365_RUNNER/bin/wine"
[ -x "$W" ] || die "runner nao encontrado: $O365_RUNNER"
[ -f "$O365_PREFIXO/drive_c/Program Files/Microsoft Office/root/Office16/$APP.EXE" ] || die "nao achei o $APP.EXE em $O365_PREFIXO"
if viva && [ -S "$(cat "$RUNDIR/ponte.caminho" 2>/dev/null)" ]; then
  SOCK="$(cat "$RUNDIR/ponte.caminho")"
else
  limpa
  SOCK="$RUNDIR/$(python3 -c 'import secrets; print(secrets.token_hex(16))').sock"
  sobe "$SOCK"
fi

# --- 3) o app. O wineserver e reiniciado para os servicos do Office receberem o ambiente novo.
export WINEPREFIX="$O365_PREFIXO" WINEDEBUG="${WINEDEBUG:--all}" SODA_IDENTITY_BRIDGE_SOCKET="$SOCK" WINEDLLOVERRIDES="winemenubuilder=d"
export FEX_APP_CONFIG="$O365_RUNNER/share/fex-emu/Config.json" FEX_APP_CONFIG_LOCATION="$O365_RUNNER/share/fex-emu"
"$O365_RUNNER/bin/wineserver" -k 2>/dev/null || true
T="$O365_PREFIXO/drive_c/ProgramData/Microsoft/Office/ClickToRunPackageLocker"
[ ! -e "$T" ] || chmod 0770 "$T"
mapfile -t ARQS < <(printf %s "${OFFICE_ARQUIVOS:-}"); unset OFFICE_ARQUIVOS
say "Abrindo $APP"
exec "$W" "C:\\Program Files\\Microsoft Office\\root\\Office16\\$APP.EXE" "${ARQS[@]}"
