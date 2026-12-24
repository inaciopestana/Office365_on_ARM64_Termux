#!/data/data/com.termux/files/usr/bin/sh
# Instala no Termux (SEM root), a partir deste repositorio clonado:
#   ~/ubuntu-chroot.sh              (o gerenciador do chroot; roda depois via su)
#   $PREFIX/bin/start               (comando 'start')
#   $PREFIX/bin/chroot-audio        (PulseAudio do Termux, chamado pelo start)
# e copia office/ para ~/tab-chroot-files (usado por 'ubuntu-chroot.sh office').
# Faz copia dos antigos (.bak), tira CR e confere a sintaxe antes de instalar.
# ANTES de tudo roda instalar-x11.sh: concede ao Termux as permissoes de instalar APKs e de
# acessar todos os arquivos, pergunta qual Termux:X11 usar (oficial ou no_pinch) e o instala.
# Tambem copia scripts/chroot/* e config/xfce/* para ~/tab-chroot-files (usados por 'apps', 'teclado', 'xfce-config').
# Uso: sh scripts/termux/instalar.sh          (SKIP_X11=1 pula essa etapa)
set -u
case "${PREFIX:-}" in
  */com.termux/*) ;;
  *) echo "ERRO: rode isto dentro do Termux (sem su)"; exit 1 ;;
esac
[ "$(id -u)" != 0 ] || { echo "ERRO: rode SEM root (sem su); os arquivos devem ficar do dono do Termux"; exit 1; }

D=$(cd "$(dirname "$0")" && pwd)          # scripts/termux

if [ "${SKIP_X11:-0}" != 1 ]; then
  [ -f "$D/instalar-x11.sh" ] || { echo "ERRO: falta $D/instalar-x11.sh (clone o repositorio inteiro)"; exit 1; }
  sh "$D/instalar-x11.sh" || { echo "ERRO: etapa do Termux:X11 falhou (SKIP_X11=1 para pular)"; exit 1; }
  echo
fi
SRC_CHROOT=$D/../ubuntu-chroot.sh
H=$HOME
P=$PREFIX/bin

for f in "$SRC_CHROOT" "$D/start" "$D/chroot-audio"; do
  [ -f "$f" ] || { echo "ERRO: falta $f (clone o repositorio inteiro)"; exit 1; }
done

TMP=$H/.inst.$$
mkdir -p "$TMP" || exit 1
trap 'rm -rf "$TMP"' EXIT

tr -d '\r' < "$SRC_CHROOT"      > "$TMP/ubuntu-chroot.sh"
tr -d '\r' < "$D/start"         > "$TMP/start"
tr -d '\r' < "$D/chroot-audio"  > "$TMP/chroot-audio"
for f in ubuntu-chroot.sh start chroot-audio; do
  sh -n "$TMP/$f" || { echo "ERRO: erro de sintaxe em $f; nada foi instalado"; exit 1; }
done

[ -f "$H/ubuntu-chroot.sh" ] && cp "$H/ubuntu-chroot.sh" "$H/ubuntu-chroot.sh.bak"
[ -f "$P/start" ]            && cp "$P/start" "$P/start.bak"
[ -f "$P/chroot-audio" ]     && cp "$P/chroot-audio" "$P/chroot-audio.bak"

cp "$TMP/ubuntu-chroot.sh" "$H/ubuntu-chroot.sh"
cp "$TMP/start"            "$P/start"
cp "$TMP/chroot-audio"     "$P/chroot-audio"
chmod 644 "$H/ubuntu-chroot.sh"
chmod 755 "$P/start" "$P/chroot-audio"

# arquivos do chroot (apps, teclado, config do XFCE): ficam em ~/tab-chroot-files e o ubuntu-chroot.sh os leva ao rootfs
REPO=$D/../..
FILES=$H/tab-chroot-files
for f in "$REPO/scripts/chroot/tab-apps" "$REPO/scripts/chroot/tab-sessao-init" "$REPO/scripts/chroot/chrome-certo" \
         "$REPO/config/xfce/xsettings.xml" "$REPO/config/xfce/autostart/center-windows.desktop"; do
  [ -f "$f" ] || { echo "ERRO: falta $f (clone o repositorio inteiro)"; exit 1; }
done
mkdir -p "$FILES/chroot" "$FILES/xfce/autostart" || exit 1
for f in tab-apps tab-sessao-init chrome-certo; do tr -d '\r' < "$REPO/scripts/chroot/$f" > "$FILES/chroot/$f"; done
bash -n "$FILES/chroot/tab-apps" 2>/dev/null || { echo "ERRO: erro de sintaxe em tab-apps"; exit 1; }
cp "$REPO"/config/xfce/*.xml "$REPO"/config/xfce/*.rc "$FILES/xfce/"
cp "$REPO"/config/xfce/autostart/* "$FILES/xfce/autostart/"

# Office 365: a pasta inteira (instalador, ponte de login, lancador e dados)
[ -f "$REPO/office/office365.py" ] || { echo "ERRO: falta $REPO/office (clone o repositorio inteiro)"; exit 1; }
[ ! -d "$FILES/office" ] || rm -rf "${FILES:?}/office"
cp -r "$REPO/office" "$FILES/office" || exit 1

echo "OK:"
ls -l "$H/ubuntu-chroot.sh" "$P/start" "$P/chroot-audio"
echo
echo "Proximos passos:"
echo "  (apps, teclado e config do XFCE foram copiados para ~/tab-chroot-files)"
echo "  sh ~/ubuntu-chroot.sh fetch                     (sem root: baixa rootfs e Mesa)"
echo "  su -c \"sh \$HOME/ubuntu-chroot.sh check\"         (com root temporario ativo)"
echo "Ou tudo de uma vez, ate o Office: sh scripts/termux/instalar-tudo.sh"
