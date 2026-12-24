#!/bin/bash
# Pacotes do Ubuntu usados pelo Office (Wine, ponte de login, instalador). Roda como ROOT dentro do chroot.
#   Termux:  su -c "sh ~/ubuntu-chroot.sh office"      (ja chama este script)
#   Ubuntu:  sudo bash dependencias.sh [idioma, ex.: en-US]
set -eu
[ "$(id -u)" = 0 ] || { echo "ERRO: rode como root" >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive
IDIOMA="${1:-pt-BR}"; LOC="$(echo "$IDIOMA" | tr - _)"
echo "$LOC" | grep -Eq '^[a-z]{2,3}_[A-Z]{2}$' || { echo "ERRO: idioma invalido: $IDIOMA (ex.: pt-BR, en-US)" >&2; exit 1; }
apt-get update
apt-get install -y --no-install-recommends \
  python3 python3-gi python3-requests gir1.2-gtk-4.0 gir1.2-adw-1 gir1.2-secret-1 \
  gnome-keyring libsecret-1-0 dbus-x11 dbus-daemon xdg-utils desktop-file-utils libglib2.0-bin shared-mime-info \
  cabextract curl ca-certificates unzip xz-utils procps util-linux locales fontconfig fonts-dejavu-core fonts-liberation \
  libfreetype6 libfontconfig1 libgnutls30t64 libgcrypt20 libgssapi-krb5-2 libkrb5-3 libdbus-1-3 libudev1 libusb-1.0-0 \
  libx11-6 libxext6 libxrender1 libxrandr2 libxi6 libxcursor1 libxinerama1 libxcomposite1 libxfixes3 libxxf86vm1 \
  libgl1 libegl1 libvulkan1 libasound2t64 libpulse0 libcups2t64 libdrm2 libv4l-0t64
for p in zenity gcr gcr4 libsecret-tools libsdl2-2.0-0 libsdl2-classic; do   # opcionais; os nomes mudam entre versoes do Ubuntu
  apt-cache show "$p" >/dev/null 2>&1 && apt-get install -y --no-install-recommends "$p" || true
done
if ! locale -a | grep -qi "^$LOC\.utf-\?8$"; then
  grep -q "^$LOC.UTF-8 " /etc/locale.gen 2>/dev/null || echo "$LOC.UTF-8 UTF-8" >> /etc/locale.gen
  locale-gen "$LOC.UTF-8"
fi
echo "RESULTADO: ok, dependencias do Office instaladas (idioma $IDIOMA)"
