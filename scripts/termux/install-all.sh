#!/data/data/com.termux/files/usr/bin/sh
# From zero to Office 365, in order: Termux -> Ubuntu 26.04 -> XFCE -> apps -> Soda -> Word, Excel and PowerPoint.
# Run it in Termux, WITHOUT su, with temporary root already active (docs/01) and Termux authorized in KernelSU:
#     sh scripts/termux/install-all.sh
# Finished stages are skipped; if something fails, run it again and it continues from there.
#   UBUNTU_USER=maria      Ubuntu user name (without it, the script asks)
#   MESA=latest            uses the newest Mesa from lfdevs instead of the build of this repository (docs/05)
#   OFFICE_LANG=en-US      Office's language (default pt-BR)
#   NO_OFFICE=1            stops before Office        SKIP_X11=1   leaves Termux:X11 alone
set -u
case "${PREFIX:-}" in */com.termux/*) ;; *) echo "ERROR: run this inside Termux (without su)"; exit 1 ;; esac
[ "$(id -u)" != 0 ] || { echo "ERROR: run it WITHOUT root; the script calls su when it needs to"; exit 1; }
D=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$D/../.." && pwd); S=$HOME/ubuntu-chroot.sh
R=/data/local/ubuntu/rootfs
stop() { echo; echo "STOPPED: $*"; echo "Fix it and run again: sh $0"; exit 1; }
stage() { echo; echo "######## $*"; }
as_root() { su -c "$1"; }
ready() { [ "$(as_root "[ -e /data/local/ubuntu/installed ] || [ -e $R/usr/bin/startxfce4 ] && echo yes")" = yes ]; }
exists() { [ "$(as_root "[ -e $R$1 ] && echo yes")" = yes ]; }

stage "0/7 checking temporary root"
[ "$(as_root 'id -u' 2>/dev/null)" = 0 ] || stop "no root: activate temporary root and authorize Termux in KernelSU (docs/01)"
echo "ok"

if ! ready; then   # asked now, so that nothing stops halfway waiting for an answer
  N=${UBUNTU_USER:-}
  until sh "$REPO/scripts/ubuntu-chroot.sh" valid-user "$N"; do
    [ -z "$N" ] || echo "'$N' cannot be used: lowercase letters, digits, _ or -, starting with a letter, and not a system name."
    printf 'Choose your user name for Ubuntu (lowercase, e.g. maria): '
    read -r N || stop "no user name; you can also run: UBUNTU_USER=maria sh $0"
  done
  UBUNTU_USER=$N
fi

stage "1/7 Termux packages"
if command -v curl >/dev/null && command -v tar >/dev/null && command -v busybox >/dev/null && command -v pulseaudio >/dev/null && command -v unzip >/dev/null; then echo "already installed"
else sh "$D/bootstrap-termux.sh" || stop "Termux packages"; fi

stage "2/7 Termux:X11 and commands"
sh "$D/install.sh" || stop "install.sh"

stage "3/7 Ubuntu 26.04 and Mesa"
if ready; then echo "Ubuntu is already installed"
else
  if exists /etc; then
    stop "there is a half-finished Ubuntu installation in $R. Delete it with: su -c \"sh $S purge\" (type YES)"
  fi
  if [ ! -f "$HOME/ubuntu-dl/rootfs.tar.gz" ] || [ ! -f "$HOME/ubuntu-dl/mesa.tar.gz" ]; then
    if [ "${MESA:-}" = latest ]; then sh "$S" fetch || stop "download"
    else
      Z=mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64
      ( cd "$REPO/mesa" && sha256sum -c SHA256SUMS && unzip -oq "$Z.zip" ) || stop "the Mesa of the repository is damaged"
      MESA_TARBALL="$REPO/mesa/$Z.tar.gz" MESA_SHA256=d3a3c239479ceff587c956b472716816a519d0608445fb7167fcf70ee01d6d81 sh "$S" fetch || stop "download"
    fi
  fi
  as_root "sh $S check"
  as_root "sh $S install ${UBUNTU_USER:-}" || stop "Ubuntu installation"
  ready || stop "Ubuntu installation"
fi

stage "4/7 XFCE desktop and apps (Chrome and the others)"
if exists /usr/bin/startxfce4; then echo "XFCE is already installed"
else as_root "sh $S desktop-install" || stop "XFCE installation"; exists /usr/bin/startxfce4 || stop "XFCE installation"; fi
if ! exists /usr/bin/google-chrome-stable; then
  echo "The Office sign-in needs Chrome; installing only Chrome."
  as_root "APPS=chrome ASSUME_YES=1 sh $S apps" || stop "Chrome installation"
fi

[ "${NO_OFFICE:-0}" != 1 ] || { echo; echo "Done, without Office. Open it with: start"; exit 0; }
stage "5/7 Office dependencies"
as_root "OFFICE_LANG=${OFFICE_LANG:-pt-BR} sh $S office" || stop "Office dependencies"

stage "6/7 and 7/7 Soda, Office and the Microsoft account"
echo "These stages run inside the desktop, because the sign-in opens Chrome."
echo "Now type:  start"
echo "A terminal opens by itself in Ubuntu, asks whether you accept Microsoft's terms and installs the modified Soda, Word, Excel and PowerPoint."
