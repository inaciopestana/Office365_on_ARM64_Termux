#!/data/data/com.termux/files/usr/bin/sh
# Installs Termux:VA 0.1.0 in Termux (NO root): https://github.com/lfdevs/termux-va (GPL-3.0). It decodes video with the chip, through
# Android's MediaCodec, for programs of the chroot; 'start' turns it on (chroot-video). Called by install-all.sh on devices with an Adreno GPU.
# Usage: sh scripts/termux/install-termux-va.sh
set -u
V=0.1.0
SHA256=e278372d65b11337d6b73d8be2399763f7273637c7b12c975a5afac7939626fb
case "${PREFIX:-}" in */com.termux/*) ;; *) echo "ERROR: run this inside Termux"; exit 1 ;; esac
[ "$(id -u)" != 0 ] || { echo "ERROR: run it WITHOUT root (without su)"; exit 1; }
have=$(dpkg-query -W -f='${Version}' termux-va 2>/dev/null)
if [ -n "$have" ] && command -v termux-va-start >/dev/null && dpkg --compare-versions "$have" ge "$V"; then echo "Termux:VA already installed: $have"; exit 0; fi
T=$(mktemp -d "${TMPDIR:-$PREFIX/tmp}/va-install.XXXXXX") || exit 1
trap 'rm -rf "${T:?}"' EXIT
curl -fsSL --retry 3 -o "$T/termux-va.deb" "https://github.com/lfdevs/termux-va/releases/download/$V/termux-va_${V}_aarch64.deb" || { echo "ERROR: Termux:VA could not be downloaded"; exit 1; }
echo "$SHA256  $T/termux-va.deb" | sha256sum -c - >/dev/null 2>&1 || { echo "ERROR: the package of Termux:VA is not the expected one; not installed"; exit 1; }
dpkg -i "$T/termux-va.deb" >/dev/null || { echo "ERROR: dpkg could not install Termux:VA"; exit 1; }
echo "Termux:VA $V installed"
