#!/data/data/com.termux/files/usr/bin/sh
# Everything, in order: Termux -> Ubuntu 26.04 -> XFCE -> apps -> look -> Office's dependencies -> opens the desktop, where Office is
# installed. setup.sh, at the root of the repository, calls this; it can also run by itself, in Termux, WITHOUT su:
#     sh scripts/termux/install-all.sh
# It asks everything at the beginning. Finished stages are skipped; if something fails, run it again and it continues from there.
# To answer without questions (all optional):
#   UBUNTU_USER=maria                  Ubuntu user name
#   OFFICE_APPS=word,excel,powerpoint  also outlook, onenote, access, publisher (never tested here), or none
#   OFFICE_LANG=en-US                  language of Office and Chrome (default pt-BR)
#   KB=us                              keyboard (default br)          LOOK=plain   leaves XFCE as Ubuntu ships it
#   XFCE_DPI=144                       scale: 96, 120, 144, 168, 192  APPS=all|none|list   other programs
#   X11_CHOICE=nopinch|normal|skip     which Termux:X11               ASK=1        asks again what was answered before
#   GRAPHICS=adreno|software           who draws, if the automatic choice is not good: the GPU or the processor (docs/05)
#   MESA=latest                        the newest Mesa from lfdevs instead of the build of this repository (docs/05)
#   NO_START=1                         does not open the desktop at the end
set -u
D=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$D/../.." && pwd); S=$HOME/ubuntu-chroot.sh
R=/data/local/ubuntu/rootfs
SETUP_LIB=1; . "$REPO/setup.sh"; unset SETUP_LIB
check_place
[ "${ANSWERED:-0}" = 1 ] || ask_all
PW=${UBUNTU_PASS:-}; unset UBUNTU_PASS     # only this script needs it, once

BEGIN=$(date +%s); T0=; LOG=$HOME/office365-setup.log
stop() { echo; echo "STOPPED: $*"; echo "Fix it and run the same command again: it continues from here."; exit 1; }
took() { [ -z "$T0" ] || { s=$(($(date +%s) - T0)); echo "        (this stage took $((s / 60)) min $((s % 60)) s)"; echo "$(date '+%Y-%m-%d %H:%M:%S') $NAME: ${s}s" >> "$LOG"; }; T0=; }
stage() { # stage <title> [what to expect]
  took; NAME=$1; T0=$(date +%s); echo; echo "######## $1"; [ -z "${2:-}" ] || echo "         $2"
}
exists() { [ "$(as_root "[ -e $R$1 ] && echo yes")" = yes ]; }
echo
echo "Installing. On the author's tablet everything takes about 8 minutes, plus the downloads (about 5 GB: 3 of them are Office)."
echo "At the end it uses about 12 GB. You can leave the device alone until the desktop opens."

stage "1/7 Termux packages" "less than 1 minute"
if command -v curl >/dev/null && command -v tar >/dev/null && command -v busybox >/dev/null && command -v pulseaudio >/dev/null && command -v unzip >/dev/null; then echo "already installed"
else sh "$D/bootstrap-termux.sh" || stop "Termux packages"; fi

stage "2/7 Termux:X11 and commands" "a few seconds"
export X11_CHOICE
sh "$D/install.sh" </dev/null || stop "install.sh"
[ -n "$(as_root 'pm path com.termux.x11' 2>/dev/null)" ] || stop "the Termux:X11 app is not installed. Run again with ASK=1 and choose one in item 6"
[ "$X11_CHOICE" != normal ] || as_root "sh $S x11-prefs" || echo "warning: the recommended settings of Termux:X11 could not be written; see docs/02b"
sed -i 's/X11_CHOICE:=[a-z-]*/X11_CHOICE:=skip/' "$ANSWERS"      # next time: it is already there
# scrcpy: on an Adreno GPU the chip decodes the video, through Termux:VA; 'start' turns it on
case ",$APPS," in *,all,*|*,scrcpy,*) graphics; [ "$GPU" != adreno ] || sh "$D/install-termux-va.sh" </dev/null || echo "warning: without Termux:VA the processor decodes the video in scrcpy; everything else works without it" ;; esac

stage "3/7 Ubuntu 26.04 and the graphics driver (Mesa)" "about 1 minute, plus a small download"
if ubuntu_ready; then echo "already installed"
else
  if exists /etc; then
    stop "there is a half-finished Ubuntu installation in $R. Delete it with: su -c \"sh $S purge\" (type YES)"
  fi
  graphics; graphics_message
  if [ ! -f "$HOME/ubuntu-dl/rootfs.tar.gz" ] || { [ "$GPU" = adreno ] && [ ! -f "$HOME/ubuntu-dl/mesa.tar.gz" ]; }; then
    if [ "$GPU" = software ]; then MESA_TARBALL=none sh "$S" fetch || stop "download"
    elif [ "${MESA:-}" = latest ]; then sh "$S" fetch || stop "download"
    else
      Z=mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64
      ( cd "$REPO/mesa" && sha256sum -c SHA256SUMS && unzip -oq "$Z.zip" ) || stop "the Mesa of the repository is damaged"
      MESA_TARBALL="$REPO/mesa/$Z.tar.gz" MESA_SHA256=d3a3c239479ceff587c956b472716816a519d0608445fb7167fcf70ee01d6d81 sh "$S" fetch || stop "download"
      rm -f "$REPO/mesa/$Z.tar.gz"      # a copy is in ~/ubuntu-dl
    fi
  fi
  if [ -n "$PW" ]; then printf '%s\n' "$PW" | as_root "GRAPHICS=$GPU PASS_STDIN=1 sh $S install $UBUNTU_USER" || stop "Ubuntu installation"
  else as_root "GRAPHICS=$GPU sh $S install $UBUNTU_USER" || stop "Ubuntu installation"; fi
  ubuntu_ready || stop "Ubuntu installation"
fi
# they were only needed to install; 'ubuntu-chroot.sh fetch' downloads them again
rm -f "$HOME/ubuntu-dl/rootfs.tar.gz" "$HOME/ubuntu-dl/mesa.tar.gz"
rmdir "$HOME/ubuntu-dl" 2>/dev/null
PW=
N=$(as_root "cat /data/local/ubuntu/user")

stage "4/7 XFCE desktop and the other programs" "about 4 minutes, plus the download (about 1.4 GB with everything)"
V="ASSUME_YES=1 APPS=$APPS KB='$KB' CHROME_LANG=$OFFICE_LANG XFCE_DPI=$XFCE_DPI"
if exists /usr/bin/startxfce4; then echo "XFCE is already installed"; as_root "sh $S refresh" </dev/null || echo "warning: the commands of the desktop were not updated"
else as_root "$V sh $S desktop-install" </dev/null || stop "XFCE installation"; exists /usr/bin/startxfce4 || stop "XFCE installation"; fi
# added to the default list later: an update brings it to an older installation too
case ",$APPS," in *,all,*|*,xclip,*) exists /usr/bin/xclip || as_root "$V APPS=xclip sh $S apps" </dev/null || echo "warning: xclip was not installed" ;; esac
case ",$APPS," in *,all,*|*,zapfast,*) exists /usr/bin/zapfast || as_root "$V APPS=zapfast sh $S apps" </dev/null || echo "warning: ZapFast was not installed; everything else works without it" ;; esac
case ",$APPS," in *,all,*|*,onedrive,*) exists /usr/local/bin/onedrive-folder || as_root "$V APPS=onedrive sh $S apps" </dev/null || echo "warning: the OneDrive folder was not installed; everything else works without it" ;; esac
case ",$APPS," in *,all,*|*,audacious,*) exists /usr/bin/audacious || as_root "$V APPS=audacious sh $S apps" </dev/null || echo "warning: Audacious was not installed; everything else works without it" ;; esac
case ",$APPS," in *,all,*|*,7zip,*) exists /usr/lib/7zip/Codecs/Rar.so || as_root "$V APPS=7zip sh $S apps" </dev/null || echo "warning: 7-Zip was not installed; everything else works without it" ;; esac
SCRCPY=5.2-0local3      # the package in scrcpy/: an older one is replaced
# also when PdfCraft was installed by hand and its apt repository is not there
case ",$APPS," in *,all,*|*,pdfcraft,*) { exists /usr/bin/pdfcraft && exists /etc/apt/sources.list.d/artcraft.sources; } || as_root "$V APPS=pdfcraft sh $S apps" </dev/null || echo "warning: PdfCraft was not installed; everything else works without it" ;; esac
case ",$APPS," in *,all,*|*,r,*) { exists /usr/bin/R && exists /usr/local/share/tab-chroot/r-mirror-1; } || as_root "$V APPS=r sh $S apps" </dev/null || echo "warning: R was not installed; everything else works without it" ;; esac
# RStudio has no apt repository: an update looks for a newer stable version. Not again if it has just been installed or looked at (last hour)
case ",$APPS," in *,all,*|*,rstudio,*) [ -n "$(as_root "find $R/usr/local/bin/rstudio -mmin -60 2>/dev/null")" ] || as_root "$V APPS=rstudio sh $S apps" </dev/null || echo "warning: RStudio was not installed or updated; everything else works without it" ;; esac
case ",$APPS," in *,all,*|*,inkscape,*) exists /usr/local/bin/inkscape || as_root "$V APPS=inkscape sh $S apps" </dev/null || echo "warning: Inkscape was not installed; everything else works without it" ;; esac
case ",$APPS," in *,all,*|*,scrcpy,*) { exists /usr/local/bin/scrcpy && exists /usr/local/bin/samsung-dex && as_root "grep -A 9 '^Package: scrcpy\$' $R/var/lib/dpkg/status" </dev/null 2>/dev/null | grep -qxF "Version: $SCRCPY"; } || as_root "$V APPS=scrcpy sh $S apps" </dev/null || echo "warning: scrcpy, or its Samsung DeX, was not installed; everything else works without it" ;; esac
# sound for ALSA programs, Thunar's hidden files and the wine command: added on 26 December 2026; programs that follow the theme, the second
# monitor and the icons in the title bars: on the 31st
exists /usr/local/share/tab-chroot/integration-5 || as_root "$V sh $S integration" </dev/null || echo "warning: the sound of some programs (docs/06) and the second monitor (docs/02b) were not set up; run the installation command again"
# until 26 December 2026 the launcher of Claude (with --no-sandbox) was not made, because its name in the package was not recognized
C=share/applications/com.anthropic.Claude.desktop
if exists "/usr/$C" && ! exists "/home/$N/.local/$C"; then as_root "$V APPS=claude sh $S apps" </dev/null || echo "warning: the launcher of Claude was not made; see docs/07"; fi
if [ "$OFFICE_APPS" != none ] && ! exists /usr/bin/google-chrome-stable; then
  echo "The Office sign-in needs Chrome; installing it."
  as_root "$V APPS=chrome sh $S apps" </dev/null || stop "Chrome installation"
fi
{ exists "/home/$N/.config/tab-chroot/kbd" && [ -z "${KB_CHANGED:-}" ]; } || as_root "$V sh $S keyboard" </dev/null || echo "warning: the keyboard layout was not saved"

stage "5/7 Look of the desktop" "about 1 minute"
if [ "$LOOK" != author ]; then echo "left as Ubuntu ships it"
elif [ -z "${LOOK_CHANGED:-}" ] && exists "/home/$N/.config/tab-chroot/look-applied"; then echo "already applied (to apply it again: su -c \"sh ~/ubuntu-chroot.sh xfce-config\")"
else as_root "$V sh $S xfce-config" </dev/null || echo "warning: the look was not applied; the desktop works without it"; fi

if [ "$OFFICE_APPS" = none ]; then took; echo; echo "Done, without Office."
else
  stage "6/7 What Office needs from Ubuntu" "less than 1 minute"
  as_root "OFFICE_LANG=$OFFICE_LANG OFFICE_APPS=$OFFICE_APPS OFFICE_TERMS=${OFFICE_TERMS:-} sh $S office" </dev/null || stop "Office dependencies"
  took
  echo; echo "######## 7/7 Office"
  echo "         This stage runs inside the desktop, which opens now, in a terminal: about 5 minutes, plus the download of about 3 GB."
  if [ -n "${OFFICE_TERMS:-}" ]; then echo "         You do not need to press anything until Chrome opens, at the end, for you to sign in."
  else echo "         If it asks whether you accept Microsoft's terms, answer there. At the end, Chrome opens for you to sign in."; fi
fi
s=$(($(date +%s) - BEGIN)); echo "$(date '+%Y-%m-%d %H:%M:%S') total until the desktop: ${s}s" >> "$LOG"
echo; echo "Total until here: $((s / 60)) min. From now on, to open the desktop, just type:  start"
[ "${NO_START:-0}" != 1 ] || exit 0
sleep 3
exec "$PREFIX/bin/start"
