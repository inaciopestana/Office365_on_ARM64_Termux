#!/bin/bash
# Ubuntu packages used by Office (Wine, sign-in bridge, installer). Runs as ROOT inside the chroot.
#   Termux:  su -c "sh ~/ubuntu-chroot.sh office"      (already calls this script)
#   Ubuntu:  sudo bash dependencies.sh [language, e.g. en-US]
set -eu
[ "$(id -u)" = 0 ] || { echo "ERROR: run as root" >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive
LANG_TAG="${1:-pt-BR}"; LOC="$(echo "$LANG_TAG" | tr - _)"
echo "$LOC" | grep -Eq '^[a-z]{2,3}_[A-Z]{2}$' || { echo "ERROR: invalid language: $LANG_TAG (e.g. pt-BR, en-US)" >&2; exit 1; }
apt-get update
apt-get install -y --no-install-recommends \
  python3 python3-gi python3-requests gir1.2-gtk-3.0 gir1.2-gtk-4.0 gir1.2-adw-1 gir1.2-secret-1 \
  gnome-keyring libsecret-1-0 dbus-x11 dbus-daemon xdg-utils desktop-file-utils libglib2.0-bin shared-mime-info \
  cabextract curl ca-certificates unzip xz-utils procps util-linux locales fontconfig fonts-dejavu-core fonts-liberation \
  libfreetype6 libfontconfig1 libgnutls30t64 libgcrypt20 libgssapi-krb5-2 libkrb5-3 libdbus-1-3 libudev1 libusb-1.0-0 \
  libx11-6 libxext6 libxrender1 libxrandr2 libxi6 libxcursor1 libxinerama1 libxcomposite1 libxfixes3 libxxf86vm1 \
  libgtk-3-0t64 libgl1 libegl1 libvulkan1 libasound2t64 libpulse0 libcups2t64 libdrm2 libv4l-0t64
for p in zenity gcr gcr4 libsecret-tools libsdl2-2.0-0 libsdl2-classic; do   # optional; the names change between Ubuntu versions
  apt-cache show "$p" >/dev/null 2>&1 && apt-get install -y --no-install-recommends "$p" || true
done
# the texts of the window that opens and saves files, and of other GTK programs, in this language
case "$LOC" in en_*) P="" ;; zh_TW|zh_HK) P=zh-hant ;; zh_*) P=zh-hans ;; *) P="${LOC%%_*}" ;; esac
[ -z "$P" ] || { apt-cache show "language-pack-gnome-$P" >/dev/null 2>&1 && apt-get install -y --no-install-recommends "language-pack-gnome-$P"; } || true
if ! locale -a | grep -qi "^$LOC\.utf-\?8$"; then
  grep -q "^$LOC.UTF-8 " /etc/locale.gen 2>/dev/null || echo "$LOC.UTF-8 UTF-8" >> /etc/locale.gen
  locale-gen "$LOC.UTF-8"
fi
apt-get clean      # the packages already installed only take space
echo "RESULT: ok, Office dependencies installed (language $LANG_TAG)"
