#!/system/bin/sh
# Alternativa para quem manda os arquivos por 'adb push' em vez de clonar o repositorio no Termux.
# Instala ubuntu-chroot.sh (home do Termux), start e chroot-audio (PATH do Termux).
#
#   adb push scripts/ubuntu-chroot.sh scripts/termux/start scripts/termux/chroot-audio scripts/termux/instalar-via-adb.sh /sdcard/Download/
#   (Termux)  su -c "sh /sdcard/Download/instalar-via-adb.sh"
#
# Serve para instalar e abrir o Ubuntu com XFCE. Os comandos apps, teclado, chrome-idioma, xfce-config e office precisam
# dos outros arquivos do repositorio: para eles, clone o repositorio no Termux e rode instalar.sh.
# So copia 3 arquivos dentro dos dados do Termux; nao toca em particoes nem no rootfs.

D=${D:-/sdcard/Download}
T=/data/data/com.termux
H=$T/files/home
P=$T/files/usr/bin

[ "$(id -u)" = 0 ] || { echo "ERRO: rode como root: su -c \"sh $0\""; exit 1; }
[ -d "$H" ] && [ -d "$P" ] || { echo "ERRO: Termux nao encontrado em $T"; exit 1; }
for f in ubuntu-chroot.sh start chroot-audio; do
  [ -f "$D/$f" ] || { echo "ERRO: falta $D/$f (adb push ... $D/)"; exit 1; }
done

OWN=$(stat -c %u:%g "$T") || { echo "ERRO: nao li o dono de $T"; exit 1; }
TMP=$H/.inst.$$
mkdir -p "$TMP" || exit 1

# remove CR (caso o arquivo tenha passado por Windows) e confere a sintaxe com o sh do Android
for f in ubuntu-chroot.sh start chroot-audio; do
  tr -d '\r' < "$D/$f" > "$TMP/$f" || { echo "ERRO: copia de $f falhou"; rm -rf "$TMP"; exit 1; }
  sh -n "$TMP/$f" || { echo "ERRO: erro de sintaxe em $f; nada foi instalado"; rm -rf "$TMP"; exit 1; }
done

# backup dos antigos
[ -f "$H/ubuntu-chroot.sh" ] && cp "$H/ubuntu-chroot.sh" "$H/ubuntu-chroot.sh.bak"
[ -f "$P/start" ] && cp "$P/start" "$P/start.bak"
[ -f "$P/chroot-audio" ] && cp "$P/chroot-audio" "$P/chroot-audio.bak"

cp "$TMP/ubuntu-chroot.sh" "$H/ubuntu-chroot.sh"
cp "$TMP/start" "$P/start"
cp "$TMP/chroot-audio" "$P/chroot-audio"
rm -rf "$TMP"

chown "$OWN" "$H/ubuntu-chroot.sh" "$P/start" "$P/chroot-audio"
chmod 644 "$H/ubuntu-chroot.sh"
chmod 755 "$P/start" "$P/chroot-audio"
restorecon "$H/ubuntu-chroot.sh" "$P/start" "$P/chroot-audio" 2>/dev/null

echo "OK:"
ls -l "$H/ubuntu-chroot.sh" "$P/start" "$P/chroot-audio"
echo
echo "Agora, no Termux (sem su):  start"
echo "(se o XFCE antigo ainda estiver aberto, feche-o antes)"
