#!/data/data/com.termux/files/usr/bin/sh
# Prepares Termux (NO root): packages used by ubuntu-chroot.sh and 'start'.
#   curl, tar     -> 'fetch' (downloads the rootfs and Mesa) and 'install' (extracts)
#   busybox       -> mount/chroot inside the script (without it, Android's toybox is used; not tested)
#   pulseaudio    -> sound of the chroot (chroot-audio)
#   unzip         -> opens the Mesa kept in mesa/
# Usage: sh scripts/termux/bootstrap-termux.sh
set -u
case "${PREFIX:-}" in
  */com.termux/*) ;;
  *) echo "ERROR: run this inside Termux"; exit 1 ;;
esac
# pkg draws a mirror at random, and sometimes that one refuses ("429 Too Many Requests"): in that case, use the main one.
# To choose another one later: termux-change-repo
# Updates everything before installing: in a freshly installed Termux, a new package with old libraries does not open
# ("CANNOT LINK EXECUTABLE ... libcrypto.so"). --force-confold: does not stop to ask about configuration files.
upgrade() { pkg "$@" upgrade -y -o Dpkg::Options::=--force-confold; }
main_mirror() {
  M=$PREFIX/etc/termux
  [ -f "$M/mirrors/default" ] || return 1
  echo "The mirror drawn at random failed; using Termux's main mirror."
  ln -sfn "$M/mirrors/default" "$M/chosen_mirrors" && upgrade --check-mirror
}
{ upgrade || main_mirror; } && pkg install -y curl tar busybox pulseaudio unzip || { echo "ERROR: pkg failed"; exit 1; }
echo
echo "OK. Next step: sh scripts/termux/install.sh"
echo "Apps needed outside Termux: Termux:X11 (APK) and the root manager (KernelSU, for example) of step 0."
