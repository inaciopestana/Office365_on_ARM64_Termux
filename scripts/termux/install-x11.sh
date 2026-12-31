#!/data/data/com.termux/files/usr/bin/sh
# Termux (NO root): Termux's permissions + choice and installation of the Termux:X11 app.
#
#   Part 1 - Termux's permissions (from the start):
#       a) "Install unknown apps"  (REQUEST_INSTALL_PACKAGES)  -> to install APKs
#       b) storage / "All files access"
#     With temporary root active (su) they are granted by themselves (appops/pm).
#     Without root, Android does NOT let a script grant them: we open the right
#     Settings screen and wait for you to turn them on.
#   Part 2 - which Termux:X11:
#       1) normal   : OFFICIAL "nightly" build (github.com/termux/termux-x11), downloaded from the internet
#       2) no_pinch : the author's build (inaciopestana/termux-x11-no_pinch), APK included in apk/,
#                     WITHOUT touchpad pinch and WITH the recommended settings as defaults (physical keyboard,
#                     touchpad, full screen) and WITH a second monitor, at 100%, when an external display is connected.
#                     Without all that, only the touchpad change: X11_CHOICE=nopinch-plain (older build)
#       3) skip     : it is already installed / I will install it myself
#
# Usage:  sh scripts/termux/install-x11.sh          (also called by install.sh)
# Without an interactive terminal, choose with variables:
#   X11_CHOICE=normal|nopinch|nopinch-plain|skip      (default without a terminal: skip)
#   X11_VARIANT=universal|sharedUid     (default: universal)
#   NO_ROOT=1                           (does not try to use su)
# Details: docs/02b-termux-x11-no-pinch.md
set -u
case "${PREFIX:-}" in
  */com.termux/*) ;;
  *) echo "ERROR: run this inside Termux (without su)"; exit 1 ;;
esac
[ "$(id -u)" != 0 ] || { echo "ERROR: run it WITHOUT root (without su)"; exit 1; }

D=$(cd "$(dirname "$0")" && pwd)
APKDIR=$D/../../apk
NIGHTLY=https://github.com/termux/termux-x11/releases/download/nightly
PKG_X11=com.termux.x11
VARIANT=${X11_VARIANT:-universal}
case "$VARIANT" in
  universal) APK_BASE=termux-x11-universal-debug ;;
  sharedUid) APK_BASE=termux-x11-universal-sharedUid-debug ;;
  *) echo "ERROR: X11_VARIANT must be universal or sharedUid"; exit 1 ;;
esac
APK_NAME=$APK_BASE.apk          # the final name (with -defaults, or the nightly one) is chosen after the question
# current names in the official nightly (upstream changed "universal-debug" to "default-release" in December 2026)
case "$VARIANT" in universal) APK_OFFICIAL=termux-x11-default-release.apk ;; *) APK_OFFICIAL=termux-x11-sharedUid-release.apk ;; esac

TMP=${TMPDIR:-$HOME}/.x11inst.$$
mkdir -p "$TMP" || exit 1
trap 'rm -rf "$TMP"' EXIT

INTERACTIVE=0; [ -t 0 ] && INTERACTIVE=1
pause() {   # pause "message"
  echo "$1"
  if [ "$INTERACTIVE" = 1 ]; then printf "  [Enter to continue] "; read _ || true; fi
}
open_settings() {   # opens one of Android's Settings screens for Termux
  am start -a "$1" -d "package:com.termux" >/dev/null 2>&1
}

# ---------- temporary root available? (only to grant/install without screens) ----------
HAVE_ROOT=0
if [ "${NO_ROOT:-0}" != 1 ] && command -v su >/dev/null 2>&1; then
  if command -v timeout >/dev/null 2>&1; then OUT=$(timeout 30 su -c id 2>/dev/null || true)
  else OUT=$(su -c id 2>/dev/null || true); fi
  case "$OUT" in *uid=0*) HAVE_ROOT=1 ;; esac
fi

echo "=== 1/2  Termux permissions ==="
if [ "$HAVE_ROOT" = 1 ]; then
  echo "Temporary root detected: granting the permissions directly."
  su -c '
    appops set com.termux REQUEST_INSTALL_PACKAGES allow
    appops set --uid com.termux MANAGE_EXTERNAL_STORAGE allow
    pm grant com.termux android.permission.WRITE_EXTERNAL_STORAGE
    pm grant com.termux android.permission.READ_EXTERNAL_STORAGE
  ' >/dev/null 2>&1 || true
  echo "State after the request (what Android answered):"
  su -c 'appops get com.termux REQUEST_INSTALL_PACKAGES; appops get --uid com.termux MANAGE_EXTERNAL_STORAGE' 2>&1 \
    | sed 's/^/  /' || true
  echo "  (if a line does not say 'allow' or does not exist in your Android/Termux version, the script goes on anyway)"
else
  echo "No root: Android requires YOU to turn on two switches, in screens that will open now."
  if command -v termux-setup-storage >/dev/null 2>&1 && [ ! -d "$HOME/storage" ]; then
    echo "  Storage: accept the request that will appear."
    termux-setup-storage; sleep 2
  fi
  open_settings android.settings.MANAGE_UNKNOWN_APP_SOURCES
  pause "  a) Turn on 'Allow from this source' (install unknown apps) for Termux. Then come back here."
  open_settings android.settings.MANAGE_APP_ALL_FILES_ACCESS_PERMISSION
  pause "  b) Turn on 'Allow access to manage all files' for Termux (if the screen does not open or has no such switch, go on)."
fi
echo "Tip: on Galaxy devices, 'Auto Blocker' may block apps from outside the store; turn it off if the installation is refused."
echo "When everything is installed you can revoke these Termux permissions in Settings > Apps."
echo

# ---------- choice ----------
[ -n "${X11_CHOICE:-}" ] || { echo "=== 2/2  Which Termux:X11? ==="; cat <<'EOF'
  1) normal   - OFFICIAL "nightly" build (termux/termux-x11), downloaded from GitHub now.
                Gets whatever the project publishes. With the tablet's keyboard cover/touchpad,
                the pinch gesture (2 fingers) on the touchpad ZOOMS the X11 screen.
  2) no_pinch - the author's build (inaciopestana/termux-x11-no_pinch), APK already included
                in this repository (apk/, no internet). Same base as the official one, but the pinch
                on the PHYSICAL touchpad does not zoom (the touch screen still does) and the pointer
                rotation fix applies only to touchpads. COMES with the author's settings
                as defaults (physical keyboard with scancodes, touchpad capture,
                full screen...; see docs/02b), and an external display becomes a second
                monitor of the desktop. It is not an official build.
                (Older build, only with the touchpad change: X11_CHOICE=nopinch-plain.)
  3) skip     - it is already installed, or I will install it myself.
EOF
}
CHOICE=${X11_CHOICE:-}
if [ -z "$CHOICE" ]; then
  if [ "$INTERACTIVE" = 1 ]; then
    while :; do
      printf "Choose [1/2/3]: "; read r || r=3
      case "$r" in 1) CHOICE=normal; break ;; 2) CHOICE=nopinch; break ;; 3) CHOICE=skip; break ;; esac
    done
  else
    echo "(no interactive terminal and no X11_CHOICE: skipping)"; CHOICE=skip
  fi
fi
case "$CHOICE" in
  1|normal) CHOICE=normal ;; 2|nopinch|no_pinch) CHOICE=nopinch ;; nopinch-plain) CHOICE=nopinch-plain ;; 3|skip) CHOICE=skip ;;
  *) echo "ERROR: invalid X11_CHOICE: $CHOICE"; exit 1 ;;
esac
[ "$CHOICE" = skip ] && { echo "Termux:X11: nothing to install."; exit 0; }

# replacing the app takes the screen away from an open desktop
if [ "$HAVE_ROOT" = 1 ] && su -c "ps -A -o ARGS" 2>/dev/null | grep -q "[C]mdEntryPoint"; then
  echo "ERROR: the desktop is open. Save your work, log out of XFCE and run this again."; exit 1
fi

# ---------- get the APK ----------
[ "$CHOICE" = nopinch ] && APK_NAME=$APK_BASE-defaults.apk
[ "$CHOICE" = normal ] && APK_NAME=$APK_OFFICIAL
APK=$HOME/$APK_NAME      # stays in HOME: Android's installer reads the file after this script ends
if [ "$CHOICE" = nopinch ] || [ "$CHOICE" = nopinch-plain ]; then
  SRC=$APKDIR/$APK_NAME
  [ -f "$SRC" ] || { echo "ERROR: missing $SRC (clone the whole repository)"; exit 1; }
  if [ -f "$APKDIR/SHA256SUMS" ]; then
    ( cd "$APKDIR" && grep " $APK_NAME\$" SHA256SUMS | sha256sum -c - ) \
      || { echo "ERROR: the SHA-256 of the APK does not match; not installing"; exit 1; }
  else
    echo "WARNING: apk/SHA256SUMS is missing; the APK was not checked"
  fi
  cp "$SRC" "$APK"
else
  command -v curl >/dev/null 2>&1 || { echo "ERROR: curl is missing (run scripts/termux/bootstrap-termux.sh)"; exit 1; }
  echo "Downloading $NIGHTLY/$APK_NAME ..."
  curl -fL --retry 3 -o "$APK" "$NIGHTLY/$APK_NAME" || { echo "ERROR: download failed. See the current names in https://github.com/termux/termux-x11/releases/tag/nightly or use X11_CHOICE=nopinch"; exit 1; }
  [ "$(head -c2 "$APK")" = PK ] || { echo "ERROR: the downloaded file does not look like an APK"; exit 1; }
  echo "SHA-256 of the download (the nightly changes; there is no fixed value to compare with):"
  sha256sum "$APK"
fi
echo "APK ready: $APK_NAME ($(wc -c < "$APK") bytes)"

# ---------- is there already a Termux:X11? (switching variants may require uninstalling) ----------
if [ "$HAVE_ROOT" = 1 ] && su -c "pm path $PKG_X11" 2>/dev/null | grep -q package:; then
  echo "Termux:X11 is already installed. The official build and no_pinch use the same upstream test key, so they should update"
  echo "each other; but the universal and sharedUid variants do NOT update each other:"
  echo "in that case, uninstall first. NOTE: new defaults only apply if the app has NO saved preferences;"
  echo "uninstalling deletes the old preferences (or run later: su -c \"sh ~/ubuntu-chroot.sh x11-prefs\")."
  if [ "$INTERACTIVE" = 1 ]; then
    printf "Uninstall the current one first? [y/N] "; read r || r=n
    case "$r" in y|Y) su -c "pm uninstall $PKG_X11" ;; esac
  fi
fi

# ---------- install ----------
if [ "$HAVE_ROOT" = 1 ]; then
  echo "Installing with root (pm install)..."
  # from a folder that Android's installer can read; given through a pipe, the APK is refused by some devices (the author's, on One UI 8.5)
  T=/data/local/tmp/termux-x11-$$.apk; SZ=$(wc -c < "$APK")
  if su -c "cp '$APK' $T && chmod 644 $T && pm install -r $T; r=\$?; rm -f $T; exit \$r" || su -c "pm install -r -S $SZ" < "$APK"; then
    rm -f "$APK"; echo "OK: Termux:X11 installed."; exit 0
  fi
  echo "pm install failed; trying Android's installer."
fi
if command -v termux-open >/dev/null 2>&1; then
  termux-open "$APK"
  pause "Confirm 'Install' on Android's screen. If it says 'App not installed' / signature conflict, uninstall the current Termux:X11 in Settings > Apps and run this again (the conflict only happens between the universal and sharedUid variants)."
else
  echo "ERROR: no termux-open (pkg install termux-tools). Copy the APK and install it by hand:"
  mkdir -p "$HOME/storage/downloads" 2>/dev/null
  cp "$APK" "$HOME/storage/downloads/" 2>/dev/null && echo "  copied to Download/$APK_NAME"
  exit 1
fi
echo "Termux:X11: installation request sent."
