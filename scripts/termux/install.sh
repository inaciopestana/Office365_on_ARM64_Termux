#!/data/data/com.termux/files/usr/bin/sh
# Installs in Termux (NO root), from this cloned repository:
#   ~/ubuntu-chroot.sh              (the chroot manager; run later through su)
#   $PREFIX/bin/start               (the 'start' command)
#   $PREFIX/bin/chroot-audio        (Termux's PulseAudio, called by start)
#   $PREFIX/bin/chroot-video        (Termux:VA, if it is installed; called by start)
# and copies office/ to ~/tab-chroot-files (used by 'ubuntu-chroot.sh office').
# Keeps a copy of the old ones (.bak), removes CR and checks the syntax before installing.
# BEFORE everything it runs install-x11.sh: gives Termux the permissions to install APKs and to
# access all files, asks which Termux:X11 to use (official or no_pinch) and installs it.
# It also copies scripts/chroot/* and config/xfce/* to ~/tab-chroot-files (used by 'apps', 'keyboard', 'xfce-config').
# Usage: sh scripts/termux/install.sh          (SKIP_X11=1 skips that stage)
set -u
case "${PREFIX:-}" in
  */com.termux/*) ;;
  *) echo "ERROR: run this inside Termux (without su)"; exit 1 ;;
esac
[ "$(id -u)" != 0 ] || { echo "ERROR: run it WITHOUT root (without su); the files must belong to Termux"; exit 1; }

D=$(cd "$(dirname "$0")" && pwd)          # scripts/termux

if [ "${SKIP_X11:-0}" != 1 ]; then
  [ -f "$D/install-x11.sh" ] || { echo "ERROR: missing $D/install-x11.sh (clone the whole repository)"; exit 1; }
  sh "$D/install-x11.sh" || { echo "ERROR: the Termux:X11 stage failed (SKIP_X11=1 to skip it)"; exit 1; }
  echo
fi
SRC_CHROOT=$D/../ubuntu-chroot.sh
H=$HOME
P=$PREFIX/bin

for f in "$SRC_CHROOT" "$D/start" "$D/chroot-audio" "$D/chroot-video"; do
  [ -f "$f" ] || { echo "ERROR: missing $f (clone the whole repository)"; exit 1; }
done

TMP=$H/.inst.$$
mkdir -p "$TMP" || exit 1
trap 'rm -rf "$TMP"' EXIT

tr -d '\r' < "$SRC_CHROOT"      > "$TMP/ubuntu-chroot.sh"
tr -d '\r' < "$D/start"         > "$TMP/start"
tr -d '\r' < "$D/chroot-audio"  > "$TMP/chroot-audio"
tr -d '\r' < "$D/chroot-video"  > "$TMP/chroot-video"
for f in ubuntu-chroot.sh start chroot-audio chroot-video; do
  sh -n "$TMP/$f" || { echo "ERROR: syntax error in $f; nothing was installed"; exit 1; }
done

[ -f "$H/ubuntu-chroot.sh" ] && cp "$H/ubuntu-chroot.sh" "$H/ubuntu-chroot.sh.bak"
[ -f "$P/start" ]            && cp "$P/start" "$P/start.bak"
[ -f "$P/chroot-audio" ]     && cp "$P/chroot-audio" "$P/chroot-audio.bak"

cp "$TMP/ubuntu-chroot.sh" "$H/ubuntu-chroot.sh"
cp "$TMP/start"            "$P/start"
cp "$TMP/chroot-audio"     "$P/chroot-audio"
cp "$TMP/chroot-video"     "$P/chroot-video"
chmod 644 "$H/ubuntu-chroot.sh"
chmod 755 "$P/start" "$P/chroot-audio" "$P/chroot-video"

# chroot files (apps, keyboard, XFCE settings): they stay in ~/tab-chroot-files and ubuntu-chroot.sh takes them to the rootfs
REPO=$D/../..
FILES=$H/tab-chroot-files
for f in "$REPO/scripts/chroot/tab-apps" "$REPO/scripts/chroot/tab-session-init" "$REPO/scripts/chroot/chrome-launch" "$REPO/scripts/chroot/onedrive-folder" \
         "$REPO/config/xfce/xsettings.xml" "$REPO/config/xfce/autostart/center-windows.desktop"; do
  [ -f "$f" ] || { echo "ERROR: missing $f (clone the whole repository)"; exit 1; }
done
mkdir -p "$FILES/chroot" "$FILES/xfce/autostart" || exit 1
for f in tab-apps tab-session-init chrome-launch onedrive-folder wine-soda tab-theme tab-second-screen inkscape-launch scrcpy-launch samsung-dex samsung-dex.svg; do tr -d '\r' < "$REPO/scripts/chroot/$f" > "$FILES/chroot/$f"; done
cp "$REPO/scripts/chroot/thunar-hidden/thunar-hidden.so" "$REPO/scripts/chroot/thunar-hidden/thunar-hidden.list" "$REPO/scripts/chroot/audacious-tray/audacious-tray.so" \
   "$REPO/scripts/chroot/electron-empty-write/electron-empty-write.so" "$REPO/scripts/chroot/inkscape-scale/inkscape-scale.so" "$REPO/scripts/chroot/xfwm4-icons/xfwm4-icons.so" "$FILES/chroot/" || exit 1
cp "$REPO/scrcpy/scrcpy_5.2_ubuntu26.04_arm64.deb" "$FILES/chroot/scrcpy.deb" || exit 1
bash -n "$FILES/chroot/tab-apps" 2>/dev/null || { echo "ERROR: syntax error in tab-apps"; exit 1; }
cp "$REPO"/config/xfce/*.xml "$REPO"/config/xfce/*.rc "$FILES/xfce/"
cp "$REPO"/config/xfce/autostart/* "$FILES/xfce/autostart/"
mkdir -p "$FILES/audacious" && cp "$REPO/config/audacious/config" "$REPO/config/audacious/plugin-registry" "$FILES/audacious/"

# Office 365: the whole folder (installer, sign-in bridge, launcher and data)
[ -f "$REPO/office/office365.py" ] || { echo "ERROR: missing $REPO/office (clone the whole repository)"; exit 1; }
[ ! -d "$FILES/office" ] || rm -rf "${FILES:?}/office"
cp -r "$REPO/office" "$FILES/office" || exit 1

echo "OK:"
ls -l "$H/ubuntu-chroot.sh" "$P/start" "$P/chroot-audio" "$P/chroot-video"
[ "${ANSWERED:-0}" != 1 ] || exit 0      # called by install-all.sh: it goes on by itself
echo
echo "Next steps:"
echo "  (apps, keyboard and XFCE settings were copied to ~/tab-chroot-files)"
echo "  sh ~/ubuntu-chroot.sh fetch                     (no root: downloads the rootfs and Mesa)"
echo "  su -c \"sh \$HOME/ubuntu-chroot.sh check\"         (with temporary root active)"
echo "Or everything at once, up to Office: sh scripts/termux/install-all.sh"
