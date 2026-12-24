#!/data/data/com.termux/files/usr/bin/sh
# Termux (SEM root): permissoes do Termux + escolha e instalacao do app Termux:X11.
#
#   Parte 1 - permissoes do Termux (desde o inicio):
#       a) "Instalar apps desconhecidos"  (REQUEST_INSTALL_PACKAGES)  -> para instalar APKs
#       b) armazenamento / "Acesso a todos os arquivos"
#     Com root temporario ativo (su) elas sao concedidas sozinhas (appops/pm).
#     Sem root o Android NAO permite conceder por script: abrimos a tela certa
#     das Configuracoes e esperamos voce ativar.
#   Parte 2 - qual Termux:X11:
#       1) normal   : build "nightly" OFICIAL (github.com/termux/termux-x11), baixado da internet
#       2) no_pinch : build do autor (inaciopestana/termux-x11-no_pinch), APK ja vem em apk/,
#                     SEM pinca do touchpad e JA COM os ajustes recomendados como padrao (teclado fisico,
#                     touchpad, tela cheia). Sem esses ajustes: X11_CHOICE=nopinch-plain (build antigo)
#       3) pular    : ja esta instalado / instalo eu mesmo
#
# Uso:  sh scripts/termux/instalar-x11.sh          (chamado tambem por instalar.sh)
# Sem terminal interativo, escolha por variavel:
#   X11_CHOICE=normal|nopinch|nopinch-plain|pular     (padrao sem terminal: pular)
#   X11_VARIANT=universal|sharedUid     (padrao: universal)
#   NO_ROOT=1                           (nao tenta usar su)
# Detalhes: docs/02b-termux-x11-no-pinch.md
set -u
case "${PREFIX:-}" in
  */com.termux/*) ;;
  *) echo "ERRO: rode isto dentro do Termux (sem su)"; exit 1 ;;
esac
[ "$(id -u)" != 0 ] || { echo "ERRO: rode SEM root (sem su)"; exit 1; }

D=$(cd "$(dirname "$0")" && pwd)
APKDIR=$D/../../apk
NIGHTLY=https://github.com/termux/termux-x11/releases/download/nightly
PKG_X11=com.termux.x11
VARIANT=${X11_VARIANT:-universal}
case "$VARIANT" in
  universal) APK_BASE=termux-x11-universal-debug ;;
  sharedUid) APK_BASE=termux-x11-universal-sharedUid-debug ;;
  *) echo "ERRO: X11_VARIANT deve ser universal ou sharedUid"; exit 1 ;;
esac
APK_NAME=$APK_BASE.apk          # o nome final (com -defaults, ou o do nightly) e escolhido depois da pergunta
# nomes atuais no nightly oficial (o projeto trocou "universal-debug" por "default-release" em dezembro de 2026)
case "$VARIANT" in universal) APK_OFICIAL=termux-x11-default-release.apk ;; *) APK_OFICIAL=termux-x11-sharedUid-release.apk ;; esac

TMP=${TMPDIR:-$HOME}/.x11inst.$$
mkdir -p "$TMP" || exit 1
trap 'rm -rf "$TMP"' EXIT

INTERATIVO=0; [ -t 0 ] && INTERATIVO=1
pausa() {   # pausa "mensagem"
  echo "$1"
  if [ "$INTERATIVO" = 1 ]; then printf "  [Enter para continuar] "; read _ || true; fi
}
abrir_config() {   # abre uma tela de Configuracoes do Android para o Termux
  am start -a "$1" -d "package:com.termux" >/dev/null 2>&1
}

# ---------- root temporario disponivel? (so para conceder/instalar sem tela) ----------
HAVE_ROOT=0
if [ "${NO_ROOT:-0}" != 1 ] && command -v su >/dev/null 2>&1; then
  if command -v timeout >/dev/null 2>&1; then OUT=$(timeout 30 su -c id 2>/dev/null || true)
  else OUT=$(su -c id 2>/dev/null || true); fi
  case "$OUT" in *uid=0*) HAVE_ROOT=1 ;; esac
fi

echo "=== 1/2  Permissoes do Termux ==="
if [ "$HAVE_ROOT" = 1 ]; then
  echo "Root temporario detectado: concedendo as permissoes direto."
  su -c '
    appops set com.termux REQUEST_INSTALL_PACKAGES allow
    appops set --uid com.termux MANAGE_EXTERNAL_STORAGE allow
    pm grant com.termux android.permission.WRITE_EXTERNAL_STORAGE
    pm grant com.termux android.permission.READ_EXTERNAL_STORAGE
  ' >/dev/null 2>&1 || true
  echo "Estado depois do pedido (o que o Android respondeu):"
  su -c 'appops get com.termux REQUEST_INSTALL_PACKAGES; appops get --uid com.termux MANAGE_EXTERNAL_STORAGE' 2>&1 \
    | sed 's/^/  /' || true
  echo "  (se uma linha nao disser 'allow' ou nao existir na sua versao do Android/Termux, o script segue assim mesmo)"
else
  echo "Sem root: o Android exige que VOCE ative duas chaves, em telas que vou abrir."
  if command -v termux-setup-storage >/dev/null 2>&1 && [ ! -d "$HOME/storage" ]; then
    echo "  Armazenamento: aceite o pedido que vai aparecer."
    termux-setup-storage; sleep 2
  fi
  abrir_config android.settings.MANAGE_UNKNOWN_APP_SOURCES
  pausa "  a) Ative 'Permitir desta fonte' (instalar apps desconhecidos) para o Termux. Depois volte aqui."
  abrir_config android.settings.MANAGE_APP_ALL_FILES_ACCESS_PERMISSION
  pausa "  b) Ative 'Permitir acesso para gerenciar todos os arquivos' para o Termux (se a tela nao abrir ou nao tiver a chave, siga em frente)."
fi
echo "Dica: no Galaxy, o 'Auto Blocker' pode barrar a instalacao de apps de fora da loja; desligue-o se a instalacao for recusada."
echo "Depois de tudo instalado voce pode revogar essas permissoes do Termux em Configuracoes > Apps."
echo

# ---------- escolha ----------
echo "=== 2/2  Qual Termux:X11? ==="
cat <<'EOF'
  1) normal   - build "nightly" OFICIAL (termux/termux-x11), baixado do GitHub agora.
                Recebe o que o projeto publicar. Com a capa-teclado/touchpad do tablet,
                o gesto de pinca (2 dedos) no touchpad da ZOOM na tela X11.
  2) no_pinch - build do autor (inaciopestana/termux-x11-no_pinch), APK ja incluido
                neste repositorio (apk/, sem internet). Mesma base do oficial, mas a pinca
                no touchpad FISICO nao da zoom (a tela touch continua dando) e a correcao
                de rotacao do ponteiro so vale para touchpads. JA VEM com os ajustes do
                autor como padrao (teclado fisico com scancodes, captura do touchpad,
                tela cheia...; veja docs/02b). Nao e um build oficial.
                (Build antigo, sem esses ajustes: X11_CHOICE=nopinch-plain.)
  3) pular    - ja esta instalado, ou vou instalar por conta propria.
EOF
ESC=${X11_CHOICE:-}
if [ -z "$ESC" ]; then
  if [ "$INTERATIVO" = 1 ]; then
    while :; do
      printf "Escolha [1/2/3]: "; read r || r=3
      case "$r" in 1) ESC=normal; break ;; 2) ESC=nopinch; break ;; 3) ESC=pular; break ;; esac
    done
  else
    echo "(sem terminal interativo e sem X11_CHOICE: pulando)"; ESC=pular
  fi
fi
case "$ESC" in
  1|normal) ESC=normal ;; 2|nopinch|no_pinch) ESC=nopinch ;; nopinch-plain) ESC=nopinch-plain ;; 3|pular) ESC=pular ;;
  *) echo "ERRO: X11_CHOICE invalido: $ESC"; exit 1 ;;
esac
[ "$ESC" = pular ] && { echo "Termux:X11: nada a instalar."; exit 0; }

# ---------- obter o APK ----------
[ "$ESC" = nopinch ] && APK_NAME=$APK_BASE-defaults.apk
[ "$ESC" = normal ] && APK_NAME=$APK_OFICIAL
APK=$HOME/$APK_NAME      # fica no HOME: o instalador do Android le o arquivo depois que este script termina
if [ "$ESC" = nopinch ] || [ "$ESC" = nopinch-plain ]; then
  SRC=$APKDIR/$APK_NAME
  [ -f "$SRC" ] || { echo "ERRO: falta $SRC (clone o repositorio inteiro)"; exit 1; }
  if [ -f "$APKDIR/SHA256SUMS" ]; then
    ( cd "$APKDIR" && grep " $APK_NAME\$" SHA256SUMS | sha256sum -c - ) \
      || { echo "ERRO: SHA-256 do APK nao confere; nao vou instalar"; exit 1; }
  else
    echo "AVISO: apk/SHA256SUMS ausente; APK nao conferido"
  fi
  cp "$SRC" "$APK"
else
  command -v curl >/dev/null 2>&1 || { echo "ERRO: falta curl (rode scripts/termux/bootstrap-termux.sh)"; exit 1; }
  echo "Baixando $NIGHTLY/$APK_NAME ..."
  curl -fL --retry 3 -o "$APK" "$NIGHTLY/$APK_NAME" || { echo "ERRO: download falhou. Veja os nomes atuais em https://github.com/termux/termux-x11/releases/tag/nightly ou use X11_CHOICE=nopinch"; exit 1; }
  [ "$(head -c2 "$APK")" = PK ] || { echo "ERRO: o arquivo baixado nao parece um APK"; exit 1; }
  echo "SHA-256 do que foi baixado (build nightly muda; nao ha valor fixo para conferir):"
  sha256sum "$APK"
fi
echo "APK pronto: $APK_NAME ($(wc -c < "$APK") bytes)"

# ---------- ja existe um Termux:X11? (trocar entre oficial e no_pinch pode exigir desinstalar) ----------
if [ "$HAVE_ROOT" = 1 ] && su -c "pm path $PKG_X11" 2>/dev/null | grep -q package:; then
  echo "Ja existe um Termux:X11 instalado. O oficial e o no_pinch usam a mesma chave de teste do projeto original e, por isso, devem atualizar"
  echo "um ao outro; mas as variantes universal e sharedUid NAO se atualizam entre si:"
  echo "nesse caso desinstale antes. ATENCAO: o padrao novo so vale se o app NAO tiver preferencias salvas;"
  echo "desinstalar apaga as preferencias antigas (ou rode depois: su -c \"sh ~/ubuntu-chroot.sh x11-prefs\")."
  if [ "$INTERATIVO" = 1 ]; then
    printf "Desinstalar o atual antes? [s/N] "; read r || r=n
    case "$r" in s|S|y|Y) su -c "pm uninstall $PKG_X11" ;; esac
  fi
fi

# ---------- instalar ----------
if [ "$HAVE_ROOT" = 1 ]; then
  echo "Instalando com root (pm install)..."
  SZ=$(wc -c < "$APK")
  if su -c "pm install -r -S $SZ" < "$APK"; then
    echo "OK: Termux:X11 instalado."; exit 0
  fi
  echo "pm install falhou; tentando pelo instalador do Android."
fi
if command -v termux-open >/dev/null 2>&1; then
  termux-open "$APK"
  pausa "Confirme 'Instalar' na tela do Android. Se aparecer 'App nao instalado' / conflito de assinatura, desinstale o Termux:X11 atual em Configuracoes > Apps e rode de novo (conflito de assinatura so ocorre entre as variantes universal e sharedUid)."
else
  echo "ERRO: sem termux-open (pkg install termux-tools). Copie o APK e instale a mao:"
  mkdir -p "$HOME/storage/downloads" 2>/dev/null
  cp "$APK" "$HOME/storage/downloads/" 2>/dev/null && echo "  copiado para Download/$APK_NAME"
  exit 1
fi
echo "Termux:X11: pedido de instalacao enviado."
