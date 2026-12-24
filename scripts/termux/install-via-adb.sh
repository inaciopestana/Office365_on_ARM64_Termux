#!/system/bin/sh
# Alternative for those who send the files with 'adb push' instead of cloning the repository in Termux.
# Installs ubuntu-chroot.sh (Termux's home), start and chroot-audio (Termux's PATH).
#
#   adb push scripts/ubuntu-chroot.sh scripts/termux/start scripts/termux/chroot-audio scripts/termux/install-via-adb.sh /sdcard/Download/
#   (Termux)  su -c "sh /sdcard/Download/install-via-adb.sh"
#
# It is enough to install and open Ubuntu with XFCE. The commands apps, keyboard, chrome-language, xfce-config and office need
# the other files of the repository: for those, clone the repository in Termux and run install.sh.
# It only copies 3 files into Termux's data; it does not touch partitions or the rootfs.

D=${D:-/sdcard/Download}
T=/data/data/com.termux
H=$T/files/home
P=$T/files/usr/bin

[ "$(id -u)" = 0 ] || { echo "ERROR: run as root: su -c \"sh $0\""; exit 1; }
[ -d "$H" ] && [ -d "$P" ] || { echo "ERROR: Termux not found in $T"; exit 1; }
for f in ubuntu-chroot.sh start chroot-audio; do
  [ -f "$D/$f" ] || { echo "ERROR: missing $D/$f (adb push ... $D/)"; exit 1; }
done

OWN=$(stat -c %u:%g "$T") || { echo "ERROR: could not read the owner of $T"; exit 1; }
TMP=$H/.inst.$$
mkdir -p "$TMP" || exit 1

# removes CR (in case the file went through Windows) and checks the syntax with Android's sh
for f in ubuntu-chroot.sh start chroot-audio; do
  tr -d '\r' < "$D/$f" > "$TMP/$f" || { echo "ERROR: copying $f failed"; rm -rf "$TMP"; exit 1; }
  sh -n "$TMP/$f" || { echo "ERROR: syntax error in $f; nothing was installed"; rm -rf "$TMP"; exit 1; }
done

# backup of the old ones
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
echo "Now, in Termux (without su):  start"
echo "(if the old XFCE is still open, close it first)"
