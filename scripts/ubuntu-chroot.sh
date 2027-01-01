#!/system/bin/sh
# ubuntu-chroot.sh -- Ubuntu 26.04 (resolute) chroot on ARM64 Android devices with root (made and tested on the Galaxy Tab S9, SM-X710).
# Adreno 6xx, 7xx and 8xx GPUs draw through /dev/kgsl-3d0 (Mesa Turnip/KGSL); with any other GPU the processor draws (software).
#
# SAFETY (designed for temporary root):
#  - everything lives in /data/local/ubuntu (an ordinary folder in /data; no block devices or partitions)
#  - no remount of /, /system, /vendor, /product, /data ...; the only "remount"
#    is of the bind of the rootfs itself (to allow suid/sudo)
#  - the chroot's /dev is a MINIMAL tmpfs: only null/zero/random/tty/pts + GPU.
#    There is NO /dev/block inside the chroot (nobody can dd/mkfs the partitions)
#  - /sys is mounted read-only
#  - 'purge' refuses to delete while anything is mounted in the rootfs
#  - when the device reboots everything is unmounted by itself; the rootfs stays in /data
#
# USAGE:
#   (Termux, NO root)   sh ~/ubuntu-chroot.sh fetch
#   (root)              su -c "sh $HOME/ubuntu-chroot.sh check"
#                       su -c "sh $HOME/ubuntu-chroot.sh install [user]"   (asks for the user name if you do not give one)
#                       su -c "sh $HOME/ubuntu-chroot.sh start [user|root]"
#                       su -c "sh $HOME/ubuntu-chroot.sh desktop-install"  (once: XFCE in the chroot)
#                       su -c "sh $HOME/ubuntu-chroot.sh desktop"          (Termux:X11 + XFCE)
#                       su -c "sh $HOME/ubuntu-chroot.sh apps"             (menu: glmark2, Chrome, Claude, Thunar, docklike...)
#                       su -c "sh $HOME/ubuntu-chroot.sh keyboard"         (keyboard layout; default ABNT2)
#                       su -c "sh $HOME/ubuntu-chroot.sh chrome-language"  (Chrome's language; default pt-BR)
#                       su -c "sh $HOME/ubuntu-chroot.sh xfce-config"      (the author's XFCE settings: panel, 150% DPI...)
#                       su -c "sh $HOME/ubuntu-chroot.sh integration"      (sound for ALSA programs, the second monitor, icons in the title bars, Windows' own files hidden in Thunar, the wine command; part of desktop-install)
#                       su -c "sh $HOME/ubuntu-chroot.sh refresh"          (the installed commands get the version of the repository)
#                       su -c "sh $HOME/ubuntu-chroot.sh x11-prefs"        (recommended Termux:X11 settings)
#                       su -c "sh $HOME/ubuntu-chroot.sh office"           (Office 365 dependencies; the rest runs by itself in the desktop)
#                       su -c "sh $HOME/ubuntu-chroot.sh run apt update"   (command as root in the chroot)
#                       su -c "sh $HOME/ubuntu-chroot.sh root"             (root shell in the chroot)
#                       su -c "sh $HOME/ubuntu-chroot.sh stop"
#                       su -c "sh $HOME/ubuntu-chroot.sh status"
#                       su -c "sh $HOME/ubuntu-chroot.sh perf on|off|status"  (governor performance)
#                       su -c "sh $HOME/ubuntu-chroot.sh purge"

set -u

TERMUX=/data/data/com.termux/files
TBIN=$TERMUX/usr/bin
DL=$TERMUX/home/ubuntu-dl
FILES=$TERMUX/home/tab-chroot-files   # apps/keyboard/XFCE settings (copied by install.sh)

ROOT_DIR=/data/local/ubuntu
R=$ROOT_DIR/rootfs
BR=$R/run/rootbridge

# options as environment variables (use: su -c "BIND_SDCARD=0 sh ... start")
# BIND_SDCARD: Android's internal storage in /mnt/sdcard (1 = on, default; 0 = off)
# BIND_EXTSD:  SD card / USB (removable volumes) in /mnt/ext/<UUID>, if present (1 = default; 0 = off)
# SDCARD_SRC:  forces the source of the internal storage (e.g. /data/media/0) if the automatic detection does not work
BIND_SDCARD=${BIND_SDCARD:-1}
BIND_EXTSD=${BIND_EXTSD:-1}
SDCARD_SRC=${SDCARD_SRC:-}

unset LD_PRELOAD
PATH=/system/bin:/system/xbin:$TBIN:$PATH

# name shown in the terminal (user@TabS9): the model of the device, unless TAB_NAME gives another
if [ -z "${TAB_NAME:-}" ]; then
  TAB_NAME=$(getprop ro.product.model 2>/dev/null | sed 's/[^A-Za-z0-9][^A-Za-z0-9]*/-/g; s/^-//; s/-$//')
  case $TAB_NAME in SM-X71[0-9]*) TAB_NAME=TabS9 ;; esac
fi
case $TAB_NAME in ''|-*|*[!A-Za-z0-9-]*) TAB_NAME=Android ;; esac

BB=$TBIN/busybox
[ -x "$BB" ] || BB=/system/bin/toybox

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

need_root() { [ "$(id -u)" = 0 ] || die "must be root. Run: su -c \"sh $0 $*\""; }

guard_path() {
  case "$R" in
    /data/local/*) ;;
    *) die "rootfs outside /data/local: $R" ;;
  esac
  [ -n "$R" ] && [ "$R" != "/" ] || die "invalid rootfs path"
}

is_mnt() { grep -q " $1 " /proc/mounts; }

# ---------------------------------------------------------------- which driver draws
# adreno:   the GPU, with the Mesa of the folder mesa/ (Adreno 6xx, 7xx and 8xx, through /dev/kgsl-3d0)
# software: everything else. The processor draws, with Ubuntu's own Mesa (llvmpipe)
# GRAPHICS=adreno or GRAPHICS=software before 'install' chooses by hand. setup.sh has the same rule.
gpu_model() { head -n1 /sys/class/kgsl/kgsl-3d0/gpu_model 2>/dev/null; }     # e.g. Adreno740v2
graphics() {
  case ${GRAPHICS:-} in adreno|software) echo "$GRAPHICS"; return ;; esac
  [ -e /dev/kgsl-3d0 ] || { echo software; return; }
  # an unknown or unreadable model counts as a new Adreno
  case $(gpu_model | sed 's/^[^0-9]*//; s/[^0-9].*//') in [1-5][0-9][0-9]) echo software ;; *) echo adreno ;; esac
}
# what this Ubuntu was installed for: 10-kgsl.sh only exists with the Mesa for Adreno
graphics_installed() { if [ -e "$R/etc/profile.d/10-kgsl.sh" ] && [ -e /dev/kgsl-3d0 ]; then echo adreno; else echo software; fi; }

# ---------------------------------------------------------------- fetch (no root)
cmd_fetch() {
  [ "$(id -u)" != 0 ] || info "warning: fetch should run in plain Termux (without su)"
  command -v curl >/dev/null 2>&1 || die "please install: pkg install curl"
  mkdir -p "$DL" || die "could not create $DL"

  # --- rootfs Ubuntu 26.04 arm64 (ubuntu-base)
  base="" f=""
  for u in https://cdimage.ubuntu.com/ubuntu-base/releases/26.04/release \
           https://cdimage.ubuntu.com/ubuntu-base/releases/resolute/release; do
    f=$(curl -fsSL "$u/" 2>/dev/null | grep -o 'ubuntu-base-26\.04[0-9.]*-base-arm64\.tar\.gz' | sort -Vu | tail -n1)
    if [ -n "$f" ]; then base=$u; break; fi
  done
  if [ -z "$f" ]; then
    info "release 26.04 is not listed; using the daily build of resolute"
    base=https://cdimage.ubuntu.com/ubuntu-base/resolute/daily/current
    f=resolute-base-arm64.tar.gz
  fi
  info "downloading $f"
  curl -fL --retry 3 -o "$DL/rootfs.tar.gz.part" "$base/$f" || die "rootfs download failed"
  want=$(curl -fsSL "$base/SHA256SUMS" | grep -F "$f" | head -n1 | cut -d' ' -f1)
  got=$(sha256sum "$DL/rootfs.tar.gz.part" | cut -d' ' -f1)
  [ -n "$want" ] || die "could not get the official SHA256 of $f"
  [ "$want" = "$got" ] || die "the SHA256 of the rootfs does NOT match (expected $want, got $got)"
  mv "$DL/rootfs.tar.gz.part" "$DL/rootfs.tar.gz"
  info "rootfs ok (sha256 verified)"

  # --- Mesa with Turnip/KGSL for containers (ubuntu_resolute_arm64 build)
  # MESA_TARBALL=/path/mesa-...tar.gz uses a local tarball (e.g. the one of the repository, folder mesa/) instead of downloading the newest;
  # MESA_SHA256=<hash> (optional) checks the hash of that file. MESA_TARBALL=none: not needed (the processor draws).
  if [ "${MESA_TARBALL:-}" = none ]; then
    info "done, without the Mesa for Adreno. Next step (root): su -c \"sh $0 install\""
    return 0
  fi
  if [ -n "${MESA_TARBALL:-}" ]; then
    [ -f "$MESA_TARBALL" ] || die "MESA_TARBALL does not exist: $MESA_TARBALL"
    mgot=$(sha256sum "$MESA_TARBALL" | cut -d' ' -f1)
    if [ -n "${MESA_SHA256:-}" ] && [ "$MESA_SHA256" != "$mgot" ]; then
      die "the SHA256 of MESA_TARBALL does NOT match (expected $MESA_SHA256, got $mgot)"
    fi
    cp "$MESA_TARBALL" "$DL/mesa.tar.gz" || die "could not copy the Mesa tarball"
    info "using the local Mesa (sha256 $mgot)"
    info "done. Next step (root): su -c \"sh $0 install\""
    return 0
  fi
  api='https://api.github.com/repos/lfdevs/mesa-for-android-container/releases?per_page=30'
  blk=$(curl -fsSL "$api" | grep -m1 -B6 'browser_download_url.*mesa-for-android-container_[^"]*ubuntu_resolute_arm64\.tar\.gz')
  murl=$(echo "$blk" | grep -o 'https://[^"]*ubuntu_resolute_arm64\.tar\.gz' | head -n1)
  mdig=$(echo "$blk" | grep '"digest"' | grep -o '[0-9a-f]\{64\}' | head -n1)
  [ -n "$murl" ] || die "could not find the ubuntu_resolute_arm64 package of mesa-for-android-container"
  info "downloading $(basename "$murl")"
  curl -fL --retry 3 -o "$DL/mesa.tar.gz.part" "$murl" || die "Mesa download failed"
  mgot=$(sha256sum "$DL/mesa.tar.gz.part" | cut -d' ' -f1)
  if [ -n "$mdig" ]; then
    [ "$mdig" = "$mgot" ] || die "the SHA256 of Mesa does NOT match"
    info "mesa ok (sha256 verified)"
  else
    info "warning: GitHub gave no digest; sha256 obtained: $mgot"
  fi
  mv "$DL/mesa.tar.gz.part" "$DL/mesa.tar.gz"

  info "done. Next step (root): su -c \"sh $0 install\""
}

# ---------------------------------------------------------------- check
cmd_check() {
  echo "uid:      $(id -u)"
  echo "kernel:   $(uname -r)"
  echo "selinux:  $(getenforce 2>/dev/null || echo '?')"
  echo "busybox:  $BB"
  echo "/data:    $(grep ' /data ' /proc/mounts | head -n1)"
  df -h /data 2>/dev/null | tail -n1
  ls -l /dev/kgsl-3d0 2>&1
  if [ -e /dev/kgsl-3d0 ]; then m=$(gpu_model); m=${m:-model not readable}; else m='no Adreno GPU here'; fi
  echo "graphics: $(graphics) ($m)"
  ls -ld /dev/dma_heap /dev/ion 2>&1
  [ -f "$DL/rootfs.tar.gz" ] && echo "rootfs.tar.gz: ok" || echo "rootfs.tar.gz: missing (run fetch)"
  if [ "$(graphics)" = software ]; then echo "mesa.tar.gz:   not needed"
  elif [ -f "$DL/mesa.tar.gz" ]; then echo "mesa.tar.gz:   ok"; else echo "mesa.tar.gz:   missing (run fetch)"; fi
}

# ---------------------------------------------------------------- mount / umount
do_mount() {
  guard_path
  # the rootfs is its own mountpoint; /data is nosuid/nodev, so suid is allowed
  # ONLY in this bind (the real /data is not touched)
  if ! is_mnt "$R"; then
    $BB mount -o bind "$R" "$R" || die "bind of the rootfs failed"
    $BB mount -o remount,bind,suid,dev "$R" 2>/dev/null \
      || info "warning: could not allow suid (sudo will not work; use 'start root')"
  fi

  mkdir -p "$R/proc" "$R/sys" "$R/dev" "$R/tmp" "$R/run" "$R/mnt"

  is_mnt "$R/proc" || $BB mount -t proc -o nosuid,nodev,noexec proc "$R/proc" \
    || die "mounting proc failed"
  # read-only sysfs: reading is enough for KGSL, and it protects the host kernel
  is_mnt "$R/sys" || $BB mount -t sysfs -o ro,nosuid,nodev,noexec sysfs "$R/sys" \
    || info "warning: sysfs was not mounted"

  # minimal /dev (tmpfs), without /dev/block
  is_mnt "$R/dev" || $BB mount -t tmpfs -o mode=755,nosuid,size=16m tmpfs "$R/dev" \
    || die "mounting tmpfs on /dev failed"

  for d in null zero full random urandom tty kgsl-3d0 kgsl ion; do
    [ -e "/dev/$d" ] || continue
    [ -e "$R/dev/$d" ] || : > "$R/dev/$d"
    is_mnt "$R/dev/$d" || $BB mount -o bind "/dev/$d" "$R/dev/$d" \
      || info "warning: bind of /dev/$d failed"
  done
  for d in dma_heap; do
    [ -d "/dev/$d" ] || continue
    mkdir -p "$R/dev/$d"
    is_mnt "$R/dev/$d" || $BB mount -o bind "/dev/$d" "$R/dev/$d" \
      || info "warning: bind of /dev/$d failed"
  done

  mkdir -p "$R/dev/pts" "$R/dev/shm"
  if ! is_mnt "$R/dev/pts"; then
    if $BB mount -t devpts -o rw,nosuid,noexec,gid=5,mode=620,ptmxmode=666,newinstance devpts "$R/dev/pts" 2>/dev/null; then
      [ -e "$R/dev/ptmx" ] || ln -s pts/ptmx "$R/dev/ptmx"
    else
      # fallback: uses Android's devpts
      $BB mount -o bind /dev/pts "$R/dev/pts" || info "warning: pts was not mounted"
      rm -f "$R/dev/ptmx"; : > "$R/dev/ptmx"
      $BB mount -o bind /dev/ptmx "$R/dev/ptmx" || true
    fi
  fi
  is_mnt "$R/dev/shm" || $BB mount -t tmpfs -o mode=1777,nosuid,nodev,size=50% tmpfs "$R/dev/shm"
  # -n: do not enter the symlink that already exists (otherwise it creates dev/fd/fd and fails on the 2nd run)
  ln -sfn /proc/self/fd   "$R/dev/fd"
  ln -sfn /proc/self/fd/0 "$R/dev/stdin"
  ln -sfn /proc/self/fd/1 "$R/dev/stdout"
  ln -sfn /proc/self/fd/2 "$R/dev/stderr"

  is_mnt "$R/tmp" || $BB mount -t tmpfs -o mode=1777,nosuid,nodev tmpfs "$R/tmp"
  is_mnt "$R/run" || $BB mount -t tmpfs -o mode=755,nosuid,nodev tmpfs "$R/run"
  # X/ICE socket folders: owned by root + sticky (avoids "Owner of /tmp/.ICE-unix should be set to root")
  mkdir -p "$R/tmp/.ICE-unix" "$R/tmp/.X11-unix"
  chown 0:0 "$R/tmp/.ICE-unix" "$R/tmp/.X11-unix" 2>/dev/null
  chmod 1777 "$R/tmp/.ICE-unix" "$R/tmp/.X11-unix"

  # optional (X11_BIND_TERMUX=1): use the socket of a termux-x11 started in Termux itself.
  # The 'desktop' command does NOT use this: it starts the X server already pointing to the chroot's /tmp.
  if [ "${X11_BIND_TERMUX:-0}" = 1 ] && [ -d "$TERMUX/usr/tmp/.X11-unix" ]; then
    mkdir -p "$R/tmp/.X11-unix"
    is_mnt "$R/tmp/.X11-unix" || $BB mount -o bind "$TERMUX/usr/tmp/.X11-unix" "$R/tmp/.X11-unix" || true
  fi

  bind_video
  # Android storage: internal in /mnt/sdcard, SD card/USB in /mnt/ext/<UUID>
  bind_storage
}

# Termux:VA (docs/14): its folder in Termux, where its socket is or will be in a few seconds (chroot-video makes it before this runs).
# If Termux has made the folder again since then, the one that is mounted is the old, empty one: it is changed.
bind_video() {
  va=$TERMUX/usr/tmp/termux-va; vr=$R/tmp/termux-va
  { [ -d "$va" ] && [ ! -L "$va" ] && [ ! -L "$vr" ]; } || return 0
  if is_mnt "$vr"; then
    [ "$(stat -c %d:%i "$va")" != "$(stat -c %d:%i "$vr")" ] || return 0
    $BB umount -l "$vr" || return 0
  fi
  mkdir -p "$vr" && $BB mount -o bind "$va" "$vr" || info "warning: the folder of Termux:VA was not mounted; the processor decodes the video in scrcpy"
}

# Looks for a source that really lists files: it depends on the mount namespace of su,
# and an empty view (just the mount point) is of no use.
find_sdcard_src() {
  for c in $SDCARD_SRC /storage/emulated/0 /mnt/pass_through/0/emulated/0 /data/media/0; do
    [ -d "$c" ] || continue
    if [ -n "$(ls -A "$c" 2>/dev/null | head -n 1)" ]; then echo "$c"; return 0; fi
  done
  return 1
}

bind_internal() {
  is_mnt "$R/mnt/sdcard" && return 0
  src=$(find_sdcard_src) || {
    info "warning: Android's internal storage was not found (tried /storage/emulated/0, /mnt/pass_through/0/emulated/0, /data/media/0); use SDCARD_SRC=/path"
    return 0
  }
  mkdir -p "$R/mnt/sdcard"
  $BB mount -o bind "$src" "$R/mnt/sdcard" || { info "warning: bind of $src failed"; return 0; }
  # flags of this bind only (the real storage is not touched)
  $BB mount -o remount,bind,nosuid,nodev "$R/mnt/sdcard" 2>/dev/null || true
  info "internal storage: $src -> /mnt/sdcard (shortcut: ~/sdcard)"
}

# Removable volumes (SD card, OTG drive) that Android already mounted: /storage/<UUID> (view
# with Android's permissions) or /mnt/media_rw/<UUID> (raw). Only mounts what IS mounted.
# Card inserted later: run start/desktop again. Before removing the card: 'stop'.
bind_external() {
  seen=" "
  for d in /storage/* /mnt/media_rw/*; do
    [ -d "$d" ] || continue
    n=${d##*/}
    case "$n" in emulated|self|sdcard*|'*'|*[!A-Za-z0-9_.-]*) continue ;; esac
    case "$seen" in *" $n "*) continue ;; esac
    for c in "/storage/$n" "/mnt/media_rw/$n"; do
      [ -d "$c" ] && is_mnt "$c" || continue
      seen="$seen$n "
      tgt="$R/mnt/ext/$n"
      if ! is_mnt "$tgt"; then
        mkdir -p "$tgt"
        $BB mount -o bind "$c" "$tgt" || { info "warning: bind of $c failed"; break; }
        $BB mount -o remount,bind,nosuid,nodev "$tgt" 2>/dev/null || true
        info "removable volume: $c -> /mnt/ext/$n (shortcut: ~/ext)"
      fi
      break
    done
  done
}

# Inside the chroot: Android groups that give the ordinary user access to the storage
# (media_rw=1023, sdcard_rw=1015) and the shortcuts ~/sdcard and ~/ext. Idempotent; only touches the rootfs.
storage_access() {
  sa_user=$(cat "$ROOT_DIR/user" 2>/dev/null)
  [ -n "$sa_user" ] && [ "$sa_user" != root ] || return 0
  [ -x "$R/usr/sbin/groupadd" ] || return 0
  enter root /bin/bash -c '
u=$1
id "$u" >/dev/null 2>&1 || exit 0
for pair in aid_media_rw:1023 aid_sdcard_rw:1015; do
  g=${pair%%:*}; n=${pair##*:}
  getent group "$g" >/dev/null || groupadd -g "$n" "$g" || continue
  id -nG "$u" | tr " " "\n" | grep -qx "$g" || usermod -aG "$g" "$u"
done
h=/home/$u
[ -d "$h" ] || exit 0
for pair in sdcard:/mnt/sdcard ext:/mnt/ext; do
  l=$h/${pair%%:*}
  [ -e "$l" ] || [ -L "$l" ] || { ln -s "${pair#*:}" "$l" && chown -h "$u:" "$l"; }
done
exit 0' _ "$sa_user" || true
}

bind_storage() {
  [ "$BIND_SDCARD" = 1 ] && bind_internal
  [ "$BIND_EXTSD" = 1 ] && bind_external
  if [ "$BIND_SDCARD" = 1 ] || [ "$BIND_EXTSD" = 1 ]; then storage_access; fi
  return 0
}

signal_chroot_procs() { # signal_chroot_procs <signal> [name]: sends it to every process of the chroot, or to those with that name; fails if there is none
  found=1
  for p in /proc/[0-9]*; do
    [ "$($BB readlink "$p/root" 2>/dev/null)" = "$R" ] || continue
    [ -z "${2:-}" ] || [ "$(cat "$p/comm" 2>/dev/null)" = "$2" ] || continue
    found=0
    kill -"$1" "${p#/proc/}" 2>/dev/null
  done
  return $found
}

kill_chroot_procs() {
  # Wine first, through its server: it ends all its programs and writes its registry. Without the server, some of them do not notice TERM
  if signal_chroot_procs INT wineserver; then
    n=0
    while [ $n -lt 10 ] && signal_chroot_procs 0 wineserver; do sleep 0.5; n=$((n + 1)); done
  fi
  signal_chroot_procs TERM || return 0
  # up to 15 s for them to end by themselves: Wine writes its registry to the disk when it closes
  n=0
  while [ $n -lt 15 ]; do
    sleep 1; n=$((n + 1))
    signal_chroot_procs 0 || return 0
  done
  signal_chroot_procs KILL && sleep 1
  return 0
}

do_umount() {
  guard_path
  stop_bridge
  kill_chroot_procs
  # children before parents (reverse order)
  for m in $(grep -Eo " $R(/[^ ]*)? " /proc/mounts | tr -d ' ' | sort -r); do
    $BB umount "$m" 2>/dev/null || $BB umount -l "$m" 2>/dev/null \
      || info "warning: could not unmount $m"
  done
}

busy() { grep -Eq " $R( |/)" /proc/mounts; }

# is another terminal using Ubuntu? ('start root', 'start run ...', apps menu...)
other_session() {
  for p in /proc/[0-9]*; do
    case "$(tr '\0' ' ' 2>/dev/null < "$p/cmdline")" in
      *ubuntu-chroot.sh\ start*|*ubuntu-chroot.sh\ run*|*ubuntu-chroot.sh\ root*|*ubuntu-chroot.sh\ apps*|*ubuntu-chroot.sh\ office*|*ubuntu-chroot.sh\ desktop-install*) return 0 ;;
    esac
  done
  return 1
}

# after the desktop closes (log out in XFCE or Ctrl+C in Termux): unmounts everything, so that nothing stays mounted by accident
leave_desktop() {
  trap '' INT TERM HUP
  perf_off
  stop_bridge
  stop_x
  if [ "${KEEP_MOUNTED:-0}" = 1 ]; then
    info "Ubuntu stays mounted (KEEP_MOUNTED=1). To unmount it: start stop"
  elif other_session; then
    info "another terminal is using Ubuntu, so it stays mounted. When you finish there: start stop"
  else
    info "closing Ubuntu's programs and unmounting it (a few seconds)..."
    do_umount
    if busy; then info "warning: something is still mounted. Run: start stop"
    else info "Ubuntu is closed and unmounted. You can close Termux. To open it again: start"; fi
  fi
}

# ---------------------------------------------------------------- enter
enter() { # enter <user|root> <command...>
  eu=$1; shift   # a variable of its own: do NOT overwrite the caller's $u
  home=/root; [ "$eu" = root ] || home=/home/$eu
  $BB chroot "$R" /usr/bin/env -i \
    HOME="$home" USER="$eu" LOGNAME="$eu" TERM="${TERM:-xterm-256color}" LANG=C.UTF-8 \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    "$@"
}

# ---------------------------------------------------------------- script that runs INSIDE the chroot
write_inside_script() {
  cat > "$R/root/setup-inside.sh" <<'INSIDE_EOF'
#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
phase=$1; U=${2:-}; NAME=${3:-TabS9}

if [ "$phase" = base ]; then
  # apt without its sandbox: the _apt user has no network on Android
  echo 'APT::Sandbox::User "root";' > /etc/apt/apt.conf.d/01android
  # no init/systemd: do not try to start services
  printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d
  chmod +x /usr/sbin/policy-rc.d

  apt-get update
  apt-get -y upgrade
  apt-get -y install --no-install-recommends sudo nano locales tzdata ca-certificates \
      curl wget less iproute2 iputils-ping procps psmisc xz-utils zstd

  locale-gen en_US.UTF-8 pt_BR.UTF-8
  update-locale LANG=pt_BR.UTF-8
  # the time zone of Android
  tz=${5:-}; case $tz in ''|/*|*..*|*[!A-Za-z0-9_+/-]*) tz=America/Sao_Paulo ;; esac
  [ -f "/usr/share/zoneinfo/$tz" ] || tz=America/Sao_Paulo
  ln -sf "/usr/share/zoneinfo/$tz" /etc/localtime
  echo "$tz" > /etc/timezone

  # Android groups (network and graphics for a non-root user)
  getent group aid_inet     >/dev/null || groupadd -g 3003 aid_inet
  getent group aid_net_raw  >/dev/null || groupadd -g 3004 aid_net_raw
  getent group aid_graphics >/dev/null || groupadd -g 1003 aid_graphics

  # the terminal shows user@TabS9 (the real host name is Android's, "localhost")
  for f in /etc/skel/.bashrc /etc/bash.bashrc /root/.bashrc; do
    [ ! -f "$f" ] || sed -i "/PS1=/s/\\\\h/$NAME/g" "$f"
  done

  if id ubuntu >/dev/null 2>&1; then userdel -r ubuntu 2>/dev/null || true; fi
  if ! id "$U" >/dev/null 2>&1; then
    G=""
    for g in sudo aid_inet aid_net_raw aid_graphics video render; do
      getent group "$g" >/dev/null && G="$G,$g"
    done
    useradd -m -s /bin/bash -G "${G#,}" "$U"
  fi
  if [ "${4:-}" != given ]; then
    echo "Set the password of the user '$U':"
    until passwd "$U"; do :; done
  fi
fi

if [ "$phase" = gpu-pre ]; then
  apt-get update
  apt-get -y install --no-install-recommends --reinstall \
      libegl-mesa0 libgbm1 libgl1-mesa-dri libglx-mesa0 mesa-libgallium mesa-vulkan-drivers \
      libvulkan1 libegl1 vulkan-tools mesa-utils mesa-utils-bin
fi

if [ "$phase" = gpu-post ]; then
  ldconfig
  # keeps apt from overwriting the Mesa with KGSL. With Ubuntu's own Mesa there is nothing to keep
  [ "${2:-adreno}" = software ] || apt-mark hold libegl-mesa0 libgbm1 libgl1-mesa-dri libglx-mesa0 mesa-libgallium mesa-vulkan-drivers
  apt-get clean   # the packages already installed only take space
fi
INSIDE_EOF
  chmod 755 "$R/root/setup-inside.sh"
}

# ---------------------------------------------------------------- install
valid_user() { # valid_user <name>: a new, ordinary Linux user name
  case $1 in
    ''|[!a-z_]*|*[!a-z0-9_-]*) return 1 ;;
    root|daemon|bin|sys|sync|games|man|lp|mail|news|uucp|proxy|www-data|backup|list|irc|nobody|_apt|ubuntu|messagebus|polkitd|systemd*|sudo|video|audio|render|users|staff|input|plugdev|tty|disk|shadow|utmp|crontab|nogroup|aid_*) return 1 ;;
  esac
  [ "${#1}" -le 32 ]
}

ask_user() { # leaves the chosen name in $U
  U=${1:-${UBUNTU_USER:-}}
  while ! valid_user "$U"; do
    [ -z "$U" ] || echo "'$U' cannot be used: lowercase letters, digits, _ or -, starting with a letter, and not a system name." >&2
    [ -t 0 ] || die "give the user name: su -c \"sh $0 install NAME\""
    printf 'Choose your user name for Ubuntu (lowercase, e.g. maria): '
    read -r U || die "no user name"
  done
}

cmd_install() {
  need_root install
  guard_path
  [ -f "$DL/rootfs.tar.gz" ] || die "missing $DL/rootfs.tar.gz (run: sh $0 fetch, in Termux without root)"
  G=$(graphics)
  [ "$G" = software ] || [ -f "$DL/mesa.tar.gz" ] || die "missing $DL/mesa.tar.gz (run: sh $0 fetch)"
  [ ! -e "$R/etc" ] || die "there is already a rootfs in $R (use 'purge' to start over)"
  [ -x "$TBIN/tar" ] || die "please install Termux's tar: pkg install tar"

  avail=$(df -k /data 2>/dev/null | tail -n1 | tr -s ' ' | cut -d' ' -f4)
  case $avail in ''|*[!0-9]*) ;; *) [ "$avail" -ge 3000000 ] || die "less than 3 GB free in /data" ;; esac
  ask_user "${1:-}"
  # install-all.sh asks for the password at the very beginning and sends it here through a pipe (never on a command line)
  PW=
  if [ "${PASS_STDIN:-0}" = 1 ]; then IFS= read -r PW || PW=; exec </dev/null; fi

  info "extracting the rootfs to $R"
  mkdir -p "$R" && chmod 755 "$ROOT_DIR" "$R"
  "$TBIN/tar" -xpf "$DL/rootfs.tar.gz" -C "$R" --numeric-owner || die "could not extract the rootfs"

  info "basic configuration"
  rm -f "$R/etc/resolv.conf"
  printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > "$R/etc/resolv.conf"
  echo "$TAB_NAME" > "$R/etc/hostname"
  printf '127.0.0.1 localhost\n127.0.1.1 %s\n::1 localhost ip6-localhost\n' "$TAB_NAME" > "$R/etc/hosts"
  mkdir -p "$R/root" "$R/etc/profile.d"
  echo "$U" > "$ROOT_DIR/user"

  if [ "$G" = adreno ]; then
    # Mesa/KGSL variables (profile.d for login shells; /etc/environment for the rest)
    cat > "$R/etc/profile.d/10-kgsl.sh" <<'KGSL_EOF'
export MESA_LOADER_DRIVER_OVERRIDE=kgsl
export TU_DEBUG=noconform
KGSL_EOF
    printf 'MESA_LOADER_DRIVER_OVERRIDE=kgsl\nTU_DEBUG=noconform\n' >> "$R/etc/environment"
  fi

  write_inside_script
  do_mount

  info "installing the base packages"
  enter root /bin/bash /root/setup-inside.sh base "$U" "$TAB_NAME" "${PW:+given}" "$(getprop persist.sys.timezone 2>/dev/null)" || { do_umount; die "base setup failed"; }
  if [ -n "$PW" ]; then
    printf '%s:%s\n' "$U" "$PW" | enter root /usr/sbin/chpasswd \
      || info "warning: the password was not accepted. Set it later with: start run passwd $U"
    PW=
  fi

  if [ "$G" = adreno ]; then info "installing Ubuntu's Mesa + the Mesa with KGSL on top"
  else info "installing Ubuntu's Mesa. No Adreno 6xx, 7xx or 8xx GPU: the processor draws everything, which is slower"; fi
  enter root /bin/bash /root/setup-inside.sh gpu-pre || { do_umount; die "gpu-pre failed"; }
  if [ "$G" = adreno ]; then
    "$TBIN/tar" -xzpf "$DL/mesa.tar.gz" -C "$R" --numeric-owner --no-overwrite-dir \
      || { do_umount; die "could not extract the KGSL Mesa"; }
  fi
  enter root /bin/bash /root/setup-inside.sh gpu-post "$G" || { do_umount; die "gpu-post failed"; }

  do_umount
  : > "$ROOT_DIR/name.done"
  : > "$ROOT_DIR/installed"   # end mark, used by install-all.sh
  info "installed. Enter with: su -c \"sh $0 start\""
  info "GPU test (inside the chroot): vulkaninfo --summary | grep -i -E 'deviceName|driverName'"
}

# ---------------------------------------------------------------- start / stop / status / purge
cmd_start() {
  need_root start
  guard_path
  [ -e "$R/etc/os-release" ] || die "rootfs not installed (run install)"
  u=${1:-}
  if [ -z "$u" ]; then u=$(cat "$ROOT_DIR/user" 2>/dev/null || echo root); fi
  do_mount
  info "inside the chroot as '$u' (exit to leave; 'stop' unmounts everything)"
  if [ "$u" = root ]; then
    enter root /bin/bash -l
  else
    enter root /bin/su -l "$u"
  fi
}

# ---------------------------------------------------------------- desktop (Termux:X11 + XFCE)
write_desktop_script() {
  cat > "$R/root/setup-desktop.sh" <<'DESKTOP_EOF'
#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
apt-get update
apt-get -y install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth \
    x11-xserver-utils x11-utils x11-xkb-utils xkb-data xfonts-base fonts-dejavu-core \
    adwaita-icon-theme xdg-utils libpulse0 pulseaudio-utils
apt-get clean
DESKTOP_EOF
  chmod 755 "$R/root/setup-desktop.sh"
}

# rewritten on EVERY 'desktop', so changes here take effect without reinstalling anything
write_start_desktop() {
  mkdir -p "$R/usr/local/bin"
  cat > "$R/usr/local/bin/start-desktop" <<'SD_EOF'
#!/bin/bash
# runs as the chroot user; called by the 'desktop' command of ubuntu-chroot.sh
# options (create the empty file in the user's home):
#   ~/.nogpu  -> software rendering (llvmpipe), without KGSL. By itself where there is no Adreno GPU, or Ubuntu was installed without its driver
#   ~/.comp   -> turns on the xfwm4 compositor (OFF by default: with Zink/Turnip
#                on Termux:X11 it tends to leave the screen white; the apps still use KGSL)
export DISPLAY=:0
# interface in English (the en_US.UTF-8 locale is generated by install)
unset LC_ALL
export LANG=en_US.UTF-8 LANGUAGE=en_US:en
export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u)
rm -rf "$XDG_RUNTIME_DIR"
mkdir -p "$XDG_RUNTIME_DIR" && chmod 700 "$XDG_RUNTIME_DIR"
export XDG_SESSION_TYPE=x11 GDK_BACKEND=x11
if [ -f "$HOME/.nogpu" ] || [ ! -e /dev/kgsl-3d0 ] || [ ! -e /etc/profile.d/10-kgsl.sh ]; then
  echo "graphics: software (the processor draws)"
  unset MESA_LOADER_DRIVER_OVERRIDE VK_LOADER_DRIVERS_DISABLE
  export LIBGL_ALWAYS_SOFTWARE=1
else
  echo "graphics: Adreno GPU"
  export MESA_LOADER_DRIVER_OVERRIDE=kgsl TU_DEBUG=noconform
  # Vulkan: hides llvmpipe (CPU) so that Wine/DXVK use Turnip (Adreno) and not the CPU
  export VK_LOADER_DRIVERS_DISABLE='*lvp*'
fi
# stale session/ICE state can leave the 2nd run with an empty screen
rm -f "$HOME/.ICEauthority"
rm -rf "$HOME/.cache/sessions"
if [ ! -f "$HOME/.comp" ]; then
  XF="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml"
  if [ ! -f "$XF" ]; then
    mkdir -p "$(dirname "$XF")"
    cat > "$XF" <<'XML_EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="use_compositing" type="bool" value="false"/>
  </property>
</channel>
XML_EOF
  else
    dbus-run-session -- xfconf-query -c xfwm4 -p /general/use_compositing -n -t bool -s false >/dev/null 2>&1 || true
  fi
fi
# an external display is placed at the right of the main one by Termux:X11 (docs/02b), so XFCE does not need to ask what to do with it.
# Only when nothing was chosen yet: what you set in Settings > Display > Advanced stays
XF="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml/displays.xml"
if [ ! -f "$XF" ]; then
  mkdir -p "$(dirname "$XF")"
  cat > "$XF" <<'XML_EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="displays" version="1.0">
  <property name="Notify" type="int" value="0"/>
</channel>
XML_EOF
elif ! grep -q 'name="Notify"' "$XF"; then
  # nothing of XFCE is running yet, so the file can be changed directly
  sed -i -E -e 's|^(<channel name="displays"[^>]*)/>|\1>\n</channel>|' -e 's|^(<channel name="displays"[^>]*[^/])>|\1>\n  <property name="Notify" type="int" value="0"/>|' "$XF"
fi
# dark theme (Adwaita-dark) as the default, applied once; change it later as you like.
# To apply it again: rm ~/.config/.dark-applied
if [ ! -f "$HOME/.config/.dark-applied" ]; then
  mkdir -p "$HOME/.config/gtk-3.0"
  cat > "$HOME/.config/gtk-3.0/settings.ini" <<'GTK_EOF'
[Settings]
gtk-theme-name=Adwaita-dark
gtk-icon-theme-name=Adwaita
gtk-application-prefer-dark-theme=0
GTK_EOF
  if dbus-run-session -- sh -c 'xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Adwaita-dark && xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s Adwaita' >/dev/null 2>&1; then
    touch "$HOME/.config/.dark-applied"
  fi
fi
# The theme alone decides whether GTK programs are light or dark. Until 31 December 2026 this preference was written as 1: Adwaita, which has both versions, then stayed
# dark after you chose the light one. Turned off once; Adwaita-dark is dark by itself
M="$HOME/.config/tab-chroot/theme-decides"
if [ ! -f "$M" ]; then
  [ ! -f "$HOME/.config/gtk-3.0/settings.ini" ] || sed -i 's/^gtk-application-prefer-dark-theme=1$/gtk-application-prefer-dark-theme=0/' "$HOME/.config/gtk-3.0/settings.ini"
  mkdir -p "${M%/*}" && : > "$M"
fi
# Claude Desktop and other programs that "follow the system" do not look at the theme of XFCE: they ask the desktop portal, which answers with
# this setting. Applied once, and only if the theme is a dark one; after that tab-theme changes it when you choose another theme. To apply it again: rm ~/.config/tab-chroot/color-scheme-applied
M="$HOME/.config/tab-chroot/color-scheme-applied"
if [ ! -f "$M" ] && command -v gsettings >/dev/null 2>&1 \
   && { [ ! -f "$HOME/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml" ] || grep -qi 'name="ThemeName".*dark' "$HOME/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"; } \
   && dbus-run-session -- gsettings set org.gnome.desktop.interface color-scheme prefer-dark >/dev/null 2>&1; then
  mkdir -p "${M%/*}" && : > "$M"
fi
# keyboard: ABNT2 (br) by default. To change it: su -c "sh ubuntu-chroot.sh keyboard" (writes ~/.config/tab-chroot/kbd = "model layout [variant]").
# applied now and again by the session's autostart (after xfsettingsd)
KBD="abnt2 br"
if [ -r "$HOME/.config/tab-chroot/kbd" ]; then
  K=$(head -n1 "$HOME/.config/tab-chroot/kbd")
  case "$K" in *[!A-Za-z0-9_\ -]*|"") ;; *) KBD=$K ;; esac
fi
set -- $KBD
SETXKB="setxkbmap -model $1 -layout $2${3:+ -variant $3}"
$SETXKB >/dev/null 2>&1
mkdir -p "$HOME/.config/autostart"
rm -f "$HOME/.config/autostart/abnt2.desktop" "$HOME/.config/autostart/teclado.desktop"   # names used by older versions
cat > "$HOME/.config/autostart/keyboard.desktop" <<ABNT_EOF
[Desktop Entry]
Type=Application
Name=Keyboard layout
Exec=$SETXKB
X-GNOME-Autostart-enabled=true
ABNT_EOF
# Thunar's side pane: "Internal SDCard" (~/sdcard) and "External SDCard" (~/ext/<name of the card>). The name of the card is different on every
# card, so its line follows the card that is in now. What was added is noted in tab-chroot/bookmarks: a line you delete does not come back.
bookmarks() {
  local file="$HOME/.config/gtk-3.0/bookmarks" ours="$HOME/.config/tab-chroot/bookmarks" uri old n=0 label d
  mkdir -p "${file%/*}" "${ours%/*}" && touch "$file" "$ours" || return 0
  has() { cut -d' ' -f1 "$1" | grep -qxF -- "$2"; }
  add() { has "$file" "$1" || printf '%s %s\n' "$1" "$2" >> "$file"; echo "$1" >> "$ours"; }
  uri="file://$HOME/sdcard"
  if mountpoint -q /mnt/sdcard && [ -d "$HOME/sdcard/" ] && ! has "$ours" "$uri"; then add "$uri" "Internal SDCard"; fi
  for d in /mnt/ext/*; do
    [ -d "$HOME/ext/${d##*/}" ] && mountpoint -q "$d" || continue
    n=$((n + 1)); label="External SDCard"; [ "$n" = 1 ] || label="$label $n"
    uri="file://$HOME/ext/${d##*/}"
    has "$ours" "$uri" && continue
    # another card was here before: its line now points to this one, with the name you gave it, if any
    old=$(grep -F "file://$HOME/ext/" "$ours" | while read -r x; do mountpoint -q "/mnt/ext/${x##*/}" || { has "$file" "$x" && echo "$x"; }; done | head -n 1)
    if [ -n "$old" ] && ! has "$file" "$uri"; then
      awk -v a="$old" -v b="$uri" '$1 == a { $0 = b substr($0, length(a) + 1) } { print }' "$file" > "$file.new" && cat "$file.new" > "$file"; rm -f "$file.new"
      grep -vxF -- "$old" "$ours" > "$ours.new"; echo "$uri" >> "$ours.new"; mv -f "$ours.new" "$ours"
    else add "$uri" "$label"; fi
  done
}
bookmarks
# the wallpaper and a copy of the panel for the second monitor of Termux:X11; the icons only on the tablet
[ ! -x /usr/local/bin/tab-second-screen ] || timeout 20 /usr/local/bin/tab-second-screen prepare
# Chrome/Electron fill Termux's terminal with harmless EGL/Xlib warnings: filter them and keep the rest in ~/.desktop.log
exec > >(grep --line-buffered -v -e glXGetMscRateOML -e XFree86-VidModeExtension > "$HOME/.desktop.log") 2>&1
exec dbus-launch --exit-with-session startxfce4
SD_EOF
  chmod 755 "$R/usr/local/bin/start-desktop"
}

# sound: programs in the chroot talk to Termux's PulseAudio (chroot-audio) at 127.0.0.1.
# If a default-server was already chosen in /etc/pulse, it is left alone.
audio_client() {
  enter root /bin/bash -c '
[ -d /etc/pulse ] || exit 0
grep -qsE "^[[:space:]]*default-server" /etc/pulse/client.conf /etc/pulse/client.conf.d/*.conf && exit 0
mkdir -p /etc/pulse/client.conf.d && echo "default-server = 127.0.0.1" > /etc/pulse/client.conf.d/10-termux.conf' \
    || info "warning: could not configure the sound of the chroot (docs/06)"
}

# installations made before this existed: user@TabS9 in the terminal, once
terminal_name() { # terminal_name <user>
  [ ! -e "$ROOT_DIR/name.done" ] || return 0
  enter root /bin/bash -c 'for f in /etc/skel/.bashrc /etc/bash.bashrc /root/.bashrc "/home/$1/.bashrc"; do
  [ ! -f "$f" ] || sed -i "/PS1=/s/\\\\h/$2/g" "$f"
done' _ "$1" "$TAB_NAME" && : > "$ROOT_DIR/name.done"
}

cmd_desktop_install() {
  need_root desktop-install
  guard_path
  [ -e "$R/etc/os-release" ] || die "rootfs not installed (run install)"
  write_desktop_script
  write_start_desktop
  do_mount
  info "installing XFCE (this may take a while)"
  enter root /bin/bash /root/setup-desktop.sh || { do_umount; die "XFCE installation failed"; }
  audio_client
  do_umount
  info "XFCE installed."
  # basic/optional apps (menu; default = all). Can be done later: su -c "sh $0 apps"
  if [ "${ASSUME_YES:-0}" = 1 ] && [ -f "$FILES/chroot/tab-apps" ]; then
    cmd_apps || info "warning: some apps failed (see above); try again later: su -c \"sh $0 apps\""
  elif [ -t 0 ] && [ -f "$FILES/chroot/tab-apps" ]; then
    printf 'Install the basic/optional apps now (Chrome, Claude, Thunar, glmark2...)? [Y/n] '
    read -r r || r=n
    case "$r" in n|N) info "ok; to do it later: su -c \"sh $0 apps\"" ;; *) cmd_apps ;; esac
  else
    info "optional apps: su -c \"sh $0 apps\""
  fi
  [ ! -f "$FILES/chroot/tab-apps" ] || cmd_integration || info "warning: the sound of some programs was not set up; try again: su -c \"sh $0 integration\""
  info "done. Now: su -c \"sh $0 desktop\""
}

# ---------------------------------------------------------------- apps, keyboard, language, XFCE settings
# The files come from the repository (scripts/chroot and config/xfce), copied by install.sh to
# ~/tab-chroot-files. Here they are placed in the rootfs and run in there.

install_helpers() {
  guard_path
  for f in chroot/tab-apps chroot/tab-session-init chroot/chrome-launch chroot/onedrive-folder chroot/wine-soda chroot/tab-theme chroot/tab-second-screen chroot/inkscape-launch chroot/scrcpy-launch chroot/scrcpy.deb chroot/samsung-dex chroot/samsung-dex.svg chroot/thunar-hidden.so chroot/thunar-hidden.list chroot/audacious-tray.so chroot/electron-empty-write.so chroot/inkscape-scale.so chroot/xfwm4-icons.so; do
    [ -f "$FILES/$f" ] || { echo "ERROR: missing $FILES/$f (run sh scripts/termux/install.sh from the repository)" >&2; return 1; }
  done
  [ -f "$FILES/xfce/xsettings.xml" ] || { echo "ERROR: missing $FILES/xfce (run install.sh)" >&2; return 1; }
  mkdir -p "$R/usr/local/bin" "$R/usr/local/share/tab-chroot/xfce"
  tr -d '\r' < "$FILES/chroot/tab-apps"        > "$R/usr/local/bin/tab-apps"
  tr -d '\r' < "$FILES/chroot/tab-session-init" > "$R/usr/local/bin/tab-session-init"
  tr -d '\r' < "$FILES/chroot/chrome-launch"    > "$R/usr/local/share/tab-chroot/chrome-launch"
  tr -d '\r' < "$FILES/chroot/onedrive-folder"  > "$R/usr/local/share/tab-chroot/onedrive-folder"
  chmod 755 "$R/usr/local/share/tab-chroot/onedrive-folder"
  # through a new file: the program may be using the old library
  for f in thunar-hidden.so audacious-tray.so electron-empty-write.so inkscape-scale.so xfwm4-icons.so; do
    cp "$FILES/chroot/$f" "$R/usr/local/share/tab-chroot/$f.new" && chmod 644 "$R/usr/local/share/tab-chroot/$f.new" && mv -f "$R/usr/local/share/tab-chroot/$f.new" "$R/usr/local/share/tab-chroot/$f"
  done
  mkdir -p "$R/usr/local/share/tab-chroot/audacious"
  for f in config plugin-registry; do [ ! -f "$FILES/audacious/$f" ] || tr -d '\r' < "$FILES/audacious/$f" > "$R/usr/local/share/tab-chroot/audacious/$f"; done
  tr -d '\r' < "$FILES/chroot/wine-soda" > "$R/usr/local/share/tab-chroot/wine-soda"
  tr -d '\r' < "$FILES/chroot/inkscape-launch" > "$R/usr/local/share/tab-chroot/inkscape-launch"
  if [ -f "$R/usr/local/bin/inkscape" ] && grep -q tab-chroot "$R/usr/local/bin/inkscape"; then
    cp "$R/usr/local/share/tab-chroot/inkscape-launch" "$R/usr/local/bin/inkscape.new" && chmod 755 "$R/usr/local/bin/inkscape.new" && mv -f "$R/usr/local/bin/inkscape.new" "$R/usr/local/bin/inkscape"
  fi
  tr -d '\r' < "$FILES/chroot/scrcpy-launch" > "$R/usr/local/share/tab-chroot/scrcpy-launch"
  cp "$FILES/chroot/scrcpy.deb" "$R/usr/local/share/tab-chroot/scrcpy.deb" && chmod 644 "$R/usr/local/share/tab-chroot/scrcpy.deb"
  if [ -f "$R/usr/local/bin/scrcpy" ] && grep -q tab-chroot "$R/usr/local/bin/scrcpy"; then
    cp "$R/usr/local/share/tab-chroot/scrcpy-launch" "$R/usr/local/bin/scrcpy.new" && chmod 755 "$R/usr/local/bin/scrcpy.new" && mv -f "$R/usr/local/bin/scrcpy.new" "$R/usr/local/bin/scrcpy"
  fi
  tr -d '\r' < "$FILES/chroot/samsung-dex.svg" > "$R/usr/local/share/tab-chroot/samsung-dex.svg"
  for f in tab-theme tab-second-screen samsung-dex; do
    tr -d '\r' < "$FILES/chroot/$f" > "$R/usr/local/share/tab-chroot/$f"
    # already installed: gets the new version
    if [ -f "$R/usr/local/bin/$f" ]; then
      cp "$R/usr/local/share/tab-chroot/$f" "$R/usr/local/bin/$f.new" && chmod 755 "$R/usr/local/bin/$f.new" && mv -f "$R/usr/local/bin/$f.new" "$R/usr/local/bin/$f"
    fi
  done
  if [ -f "$R/usr/local/bin/wine" ] && [ ! -L "$R/usr/local/bin/wine" ] && grep -q tab-chroot "$R/usr/local/bin/wine"; then
    cp "$R/usr/local/share/tab-chroot/wine-soda" "$R/usr/local/bin/wine.new" && chmod 755 "$R/usr/local/bin/wine.new" && mv -f "$R/usr/local/bin/wine.new" "$R/usr/local/bin/wine"
  fi
  tr -d '\r' < "$FILES/chroot/thunar-hidden.list" > "$R/usr/local/share/tab-chroot/thunar-hidden.list"; chmod 644 "$R/usr/local/share/tab-chroot/thunar-hidden.list"
  # already installed: gets the new version (the item 'onedrive' of tab-apps installs it)
  if [ -f "$R/usr/local/bin/onedrive-folder" ] && ! cmp -s "$R/usr/local/share/tab-chroot/onedrive-folder" "$R/usr/local/bin/onedrive-folder"; then
    cp -p "$R/usr/local/share/tab-chroot/onedrive-folder" "$R/usr/local/bin/onedrive-folder.new" && mv -f "$R/usr/local/bin/onedrive-folder.new" "$R/usr/local/bin/onedrive-folder"
  fi
  chmod 755 "$R/usr/local/bin/tab-apps" "$R/usr/local/bin/tab-session-init" "$R/usr/local/share/tab-chroot/chrome-launch"
  mkdir -p "$R/usr/local/share/tab-chroot/xfce/autostart"
  cp "$FILES"/xfce/*.xml "$FILES"/xfce/*.rc "$R/usr/local/share/tab-chroot/xfce/"
  cp "$FILES"/xfce/autostart/* "$R/usr/local/share/tab-chroot/xfce/autostart/"
  chmod 644 "$R"/usr/local/share/tab-chroot/xfce/*.xml "$R"/usr/local/share/tab-chroot/xfce/*.rc "$R"/usr/local/share/tab-chroot/xfce/autostart/*
}

# run_tab <subcommand>: runs /usr/local/bin/tab-apps <subcommand> as root in the chroot.
# Passes on APPS, KB, CHROME_LANG, XFCE_DPI and ASSUME_YES if they are set (su -c "APPS=chrome sh ... apps").
run_tab() {
  sub=$1
  need_root "$sub"
  guard_path
  [ -e "$R/etc/os-release" ] || die "rootfs not installed (run install)"
  [ -x "$R/usr/bin/startxfce4" ] || die "XFCE not installed (run: su -c \"sh $0 desktop-install\")"
  tab_u=$(cat "$ROOT_DIR/user" 2>/dev/null || echo "")
  [ -n "$tab_u" ] && [ "$tab_u" != root ] || die "the chroot user is not defined (run install)"
  install_helpers || die "could not prepare the files of the repository"
  do_mount
  set -- "TAB_USER=$tab_u"
  [ -n "${APPS:-}" ]        && set -- "$@" "APPS=$APPS"
  [ -n "${KB:-}" ]          && set -- "$@" "KB=$KB"
  [ -n "${CHROME_LANG:-}" ] && set -- "$@" "CHROME_LANG=$CHROME_LANG"
  [ -n "${XFCE_DPI:-}" ]    && set -- "$@" "XFCE_DPI=$XFCE_DPI"
  [ -n "${ASSUME_YES:-}" ]  && set -- "$@" "ASSUME_YES=$ASSUME_YES"
  # no unmount at the end (like 'run'): if the desktop is open, it keeps working
  enter root "$@" /bin/bash /usr/local/bin/tab-apps "$sub"
}
cmd_apps()            { run_tab apps; }
cmd_keyboard()        { run_tab keyboard; }
cmd_chrome_language() { run_tab chrome-language; }
cmd_xfce_config()     { run_tab xfce-config; }
cmd_integration()     { run_tab integration; }
# only the files of the repository: the commands that are already installed get their new version (install-all.sh, at each update)
cmd_refresh() {
  need_root refresh
  guard_path
  [ -e "$R/etc/os-release" ] || die "rootfs not installed (run install)"
  install_helpers || die "could not prepare the files of the repository"
}

# ---------------------------------------------------------------- Office 365 (ARM64 hybrid, version 2108): Word, Excel, PowerPoint
# As root: copies the office/ folder of the repository to the rootfs, installs the dependencies and leaves an autostart that,
# when the desktop opens, runs 'office365 install' in a terminal (the sign-in needs Chrome and the session's keyring).
# OFFICE_LANG=en-US changes Office's language (default pt-BR). OFFICE_APPS=word,excel chooses the apps (default word,excel,powerpoint).
# OFFICE_AUTO=0 does not create the autostart.
cmd_office() {
  need_root office
  guard_path
  [ -x "$R/usr/bin/startxfce4" ] || die "XFCE not installed (run: su -c \"sh $0 desktop-install\")"
  of_u=$(cat "$ROOT_DIR/user" 2>/dev/null || echo "")
  [ -n "$of_u" ] && [ "$of_u" != root ] || die "the chroot user is not defined (run install)"
  [ -f "$FILES/office/office365.py" ] || die "missing $FILES/office (run sh scripts/termux/install.sh from the repository)"
  of_i=${OFFICE_LANG:-pt-BR}
  case $of_i in [a-z][a-z]-[A-Z][A-Z]|[a-z][a-z][a-z]-[A-Z][A-Z]) ;; *) die "invalid OFFICE_LANG: $of_i (e.g. pt-BR, en-US)" ;; esac
  of_a=${OFFICE_APPS:-}
  case $of_a in *[!a-z,]*) die "invalid OFFICE_APPS: $of_a (e.g. word,excel,powerpoint)" ;; esac
  # the day the person accepted Microsoft's terms at the beginning (setup.sh); empty: the desktop asks
  of_t=${OFFICE_TERMS:-}
  case $of_t in ''|[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) die "invalid OFFICE_TERMS" ;; esac
  of_free=$(df -k "$R" | awk 'END {print $(NF-2)}')
  # with Office already installed this only updates the files: the space is not needed
  [ ! -d "$R/home/$of_u/.wine-office365/drive_c/Program Files/Microsoft Office/root/Office16" ] || of_free=
  case $of_free in ''|*[!0-9]*) ;; *) [ "$of_free" -ge 10000000 ] || die "Office needs about 10 GB free in /data" ;; esac
  install_helpers || die "could not prepare the files of the repository"
  D=$R/usr/local/share/tab-chroot/office
  [ ! -d "$D" ] || rm -rf "${D:?}"
  mkdir -p "$D" && cp -r "$FILES/office/." "$D/" || die "could not copy the office folder"
  chown -R 0:0 "$D"; chmod -R a+rX "$D"
  do_mount
  info "installing the Office dependencies"
  enter root /bin/bash /usr/local/share/tab-chroot/office/dependencies.sh "$of_i" || die "the Office dependencies failed"
  if [ "${OFFICE_AUTO:-1}" = 1 ]; then
    enter root /bin/bash /usr/local/share/tab-chroot/office/first-run.sh prepare "$of_u" "$of_i" "$of_a" "$of_t" || die "could not prepare the first run"
    info "done. Open the desktop with 'start': the Office installation begins by itself in a terminal"
  else
    info "done. In a terminal of the desktop: python3 /usr/local/share/tab-chroot/office/office365.py install --language $of_i${of_a:+ --apps $of_a}"
  fi
}

# ---------------------------------------------------------------- Termux:X11 settings (any APK)
# Writes the values used on the author's tablet to the app's preferences file (as root).
# The same values are already the DEFAULTS in the fork's APK (docs/02b), but defaults only apply to a new installation;
# this command is for the official nightly or for those who had already configured the app.
X11_PREFS_B='showAdditionalKbd=false showIMEWhileExternalConnected=false preferScancodes=true hardwareKbdScancodesWorkaround=false dexMetaKeyCapture=true pauseKeyInterceptingWithEsc=true pointerCapture=true tapToMove=false zoomFollowsCursor=false fullscreen=true'
X11_PREFS_S='transformCapturedPointer=at touchMode=3'   # touchMode: 1 trackpad, 2 simulated touchscreen, 3 direct touch

cmd_x11_prefs() {
  need_root x11-prefs
  D=/data/data/com.termux.x11
  [ -d "$D" ] || die "Termux:X11 is not installed (run install.sh)"
  PF=$D/shared_prefs/com.termux.x11_preferences.xml
  info "this writes the recommended settings to $PF (backup .bak-<date> beside it)"
  info "the Termux:X11 app will be closed now"
  am force-stop com.termux.x11 >/dev/null 2>&1
  own=$(stat -c %u "$D" 2>/dev/null) || die "could not read the owner of $D"
  mkdir -p "$D/shared_prefs"
  TMPF=$D/shared_prefs/.tab-prefs.$$
  chown "$own:$own" "$D/shared_prefs" 2>/dev/null
  if [ -f "$PF" ]; then
    cp -p "$PF" "$PF.bak-$(date +%Y%m%d%H%M%S)" || die "backup failed"
    cp "$PF" "$TMPF"
  else
    : > "$TMPF"
  fi
  # removes the old keys, the closing </map> and the empty <map />; then adds the new ones
  pat=""
  for kv in $X11_PREFS_B $X11_PREFS_S; do pat="$pat -e name=\"${kv%%=*}\""; done
  # shellcheck disable=SC2086
  grep -v -e '</map>' -e '<map />' -e '<?xml' -e '^<map>' $pat "$TMPF" > "$TMPF.2"
  {
    echo "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>"
    echo "<map>"
    cat "$TMPF.2"
    for kv in $X11_PREFS_B; do echo "    <boolean name=\"${kv%%=*}\" value=\"${kv#*=}\" />"; done
    for kv in $X11_PREFS_S; do echo "    <string name=\"${kv%%=*}\">${kv#*=}</string>"; done
    echo "</map>"
  } > "$TMPF"
  rm -f "$TMPF.2"
  mv "$TMPF" "$PF" || die "could not write $PF"
  chown "$own:$own" "$PF"; chmod 660 "$PF"
  restorecon "$PF" 2>/dev/null
  info "done. Open Termux:X11 and check it in Preferences (docs/02b)."
  grep -E 'name="(fullscreen|pointerCapture|transformCapturedPointer|touchMode|preferScancodes)"' "$PF"
}

stop_x() {
  am broadcast -a com.termux.x11.ACTION_STOP -p com.termux.x11 >/dev/null 2>&1
  for p in /proc/[0-9]*; do
    case "$(tr '\0' ' ' 2>/dev/null < "$p/cmdline")" in
      *com.termux.x11.CmdEntryPoint*) kill "${p#/proc/}" 2>/dev/null ;;
    esac
  done
  # Termux:X11 app restarted from scratch: keeps it from staying connected to the old X server
  am force-stop com.termux.x11 >/dev/null 2>&1
}

# kills leftovers of the previous XFCE session (only processes of the desktop user)
clean_session() {
  enter root /usr/bin/pkill -u "$u" -f \
    'xfce4-session|xfwm4|xfsettingsd|xfdesktop|xfce4-panel|Thunar|xfconfd|xfce4-notifyd|dbus-daemon|dbus-launch|at-spi|gvfs|xiccd' \
    >/dev/null 2>&1
  sleep 1
  rm -rf "$R"/tmp/runtime-* 2>/dev/null
  rm -f "$R"/tmp/.ICE-unix/* 2>/dev/null
}

wait_x_sock() {
  i=0
  while [ "$i" -lt 24 ]; do
    [ -S "$R/tmp/.X11-unix/X0" ] && return 0
    sleep 0.5
    i=$((i + 1))
  done
  return 1
}

# Termux:X11's X server running as root, with TMPDIR = the chroot's /tmp
# (the way documented in the termux-x11 README for chroots)
start_x() {
  stop_x
  sleep 1
  rm -f "$R/tmp/.X11-unix/X0" "$R/tmp/.X0-lock"
  mkdir -p "$R/tmp/.X11-unix" && chmod 1777 "$R/tmp/.X11-unix"
  cp_path=$(/system/bin/pm path com.termux.x11 2>/dev/null | head -n1 | cut -d: -f2)
  [ -n "$cp_path" ] || die "the Termux:X11 app (com.termux.x11) is not installed"
  (
    unset LD_LIBRARY_PATH
    export CLASSPATH="$cp_path" TMPDIR="$R/tmp" XDG_RUNTIME_DIR="$R/tmp"
    exec nohup /system/bin/app_process / com.termux.x11.CmdEntryPoint :0 -ac \
      > "$ROOT_DIR/x11.log" 2>&1
  ) &
  wait_x_sock || return 1
  chmod 777 "$R/tmp/.X11-unix/X0" 2>/dev/null
  return 0
}

# An external display shows the desktop smaller, so that things there have the size of 100% (docs/02b). For that the app has to know the scale of the
# desktop: its default is 150%, the one of this installation. It is told only when the scale is another one than the last time, so what you
# choose in the app stays. The official app does not have this.
external_scale() { # external_scale <user>
  local f="$R/home/$1/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml" d w s
  d=$(sed -n 's/.*name="DPI" type="int" value="\([0-9]*\)".*/\1/p' "$f" 2>/dev/null | head -n 1); [ -n "$d" ] || d=96
  w=$(sed -n 's/.*name="WindowScalingFactor" type="int" value="\([1-4]\)".*/\1/p' "$f" 2>/dev/null | head -n 1)
  s=$((d * ${w:-1} * 100 / 96)); [ "$s" -ge 100 ] || s=100; [ "$s" -le 300 ] || s=300
  [ "$s" != "$(cat "$ROOT_DIR/external.scale" 2>/dev/null || echo 150)" ] || return 0
  case $(am broadcast -a com.termux.x11.CHANGE_PREFERENCE -p com.termux.x11 --es externalScale "$s" 2>/dev/null) in
    *result=2*) echo "$s" > "$ROOT_DIR/external.scale" ;;
  esac
  return 0
}

# The size of the screen of the device, the longer side first: Inkscape opens larger there than on an external display (scripts/chroot/inkscape-launch)
tablet_size() {
  local s
  s=$(wm size 2>/dev/null | sed -n 's/.*size: \([0-9][0-9]*\)x\([0-9][0-9]*\).*/\1 \2/p' | tail -n 1)      # "Override size", if there is one, comes last
  case $s in *' '*) ;; *) return 0 ;; esac
  [ "${s% *}" -ge "${s#* }" ] || s="${s#* } ${s% *}"
  mkdir -p "$R/usr/local/share/tab-chroot" && echo "$s" > "$R/usr/local/share/tab-chroot/tablet-size" && chmod 644 "$R/usr/local/share/tab-chroot/tablet-size"
}

# ---- sudo bridge (only while 'desktop' is active)
# The real sudo is killed by DEFEX. So: the rootbridge-sudo client (inside the chroot) notifies,
# through a FIFO only the desktop user can write to, a daemon that runs OUTSIDE the chroot; the daemon calls
# rootbridge-run as root INSIDE the chroot (no setuid). Only the desktop user can
# ask, and the command runs as root of the chroot (not of Android: no /dev/block, /sys read-only).
# The runner opens the client's terminal through /proc/PID/fd/N, so apt/nano/etc work normally.
# WARNING: in Ubuntu 26.04 /usr/bin/sudo is an ABSOLUTE symlink (-> /etc/alternatives/sudo). Writing
# to it from outside (host) would follow the symlink to Android's /etc. That is why the host only writes to
# /usr/local/lib (a real folder) and /usr/bin/sudo is replaced INSIDE the chroot (install_bridge_sudo).
write_bridge_files() {
  mkdir -p "$R/usr/local/lib" "$R/usr/local/bin"
  rm -f "$R/usr/local/lib/rootbridge-run" "$R/usr/local/lib/rootbridge-sudo"   # never write through a symlink
  cat > "$R/usr/local/lib/rootbridge-run" <<'RB_EOF'
#!/bin/bash
# runs as ROOT inside the chroot; called by the daemon of ubuntu-chroot.sh
pid=$1; uid=$2
B=/run/rootbridge; st=$B/st
case "$pid" in ''|*[!0-9]*) exit 1 ;; esac
case "$uid" in ''|*[!0-9]*) exit 1 ;; esac
fin() { echo "$1" > "$st/done.$pid.tmp"; chown "$uid" "$st/done.$pid.tmp"; mv -f "$st/done.$pid.tmp" "$st/done.$pid"; }
: > "$st/ack.$pid"; chown "$uid" "$st/ack.$pid"
[ "$(stat -c %u "/proc/$pid" 2>/dev/null)" = "$uid" ] || { echo "runner: /proc/$pid does not belong to uid $uid (owner: $(stat -c %u "/proc/$pid" 2>&1))" >&2; fin 126; exit 0; }
af=/tmp/.sudo-args.$pid
{ [ -f "$af" ] && [ ! -L "$af" ] && [ "$(stat -c %u "$af")" = "$uid" ]; } || { echo "runner: invalid argument file: $af" >&2; fin 126; exit 0; }
mapfile -d '' -t rec < "$af"
cwd=${rec[0]}; term=${rec[1]}; argv=("${rec[@]:2}")
[ "${#argv[@]}" -gt 0 ] || { echo "runner: empty command" >&2; fin 2; exit 0; }
# each fd by itself; if the client has a socket/file that cannot be reopened, falls back to /dev/null
#   (do NOT use "{ exec 2>>x; } 2>/dev/null": bash undoes the exec when it leaves the group and stderr went back to the log)
if ( : <"/proc/$pid/fd/0" ) 2>/dev/null; then exec 0<"/proc/$pid/fd/0"; else exec 0</dev/null; fi
if ( : >>"/proc/$pid/fd/1" ) 2>/dev/null; then exec 1>>"/proc/$pid/fd/1"; else exec 1>/dev/null; fi
if ( : >>"/proc/$pid/fd/2" ) 2>/dev/null; then exec 2>>"/proc/$pid/fd/2"; else exec 2>&1; fi
export TERM=${term:-xterm-256color}
cd "$cwd" 2>/dev/null || cd /
# watcher: the client creates int.PID on Ctrl-C; then TERM is sent to the command's group
setsid -- "${argv[@]}" <&0 &
cpid=$!
(
  while :; do
    sleep 0.2
    if [ -e "$st/int.$pid" ]; then rm -f "$st/int.$pid"; kill -TERM -- "-$cpid" 2>/dev/null; fi
  done
) </dev/null >/dev/null 2>&1 &
wpid=$!
wait "$cpid"; rc=$?
kill "$wpid" 2>/dev/null
fin "$rc"
RB_EOF
  chmod 755 "$R/usr/local/lib/rootbridge-run"

  cat > "$R/usr/local/lib/rootbridge-sudo" <<'SUDO_EOF'
#!/bin/bash
# sudo through the bridge (the real sudo is killed by Samsung DEFEX). Runs as root INSIDE the chroot.
B=/run/rootbridge
st=$B/st
shell=0; login=0
while [ $# -gt 0 ]; do
  case $1 in
    -E|-H|-n|-S|-k|-K|-b|-A|--preserve-env|--set-home|--non-interactive|--stdin) shift ;;
    -v|--validate) exit 0 ;;
    -s|--shell) shell=1; shift ;;
    -i|--login) login=1; shift ;;
    -u|--user) if [ "${2:-}" = root ]; then shift 2; else echo "sudo: only the root user is supported" >&2; exit 1; fi ;;
    --) shift; break ;;
    -*) echo "sudo: unsupported option: $1" >&2; exit 1 ;;
    *) break ;;
  esac
done
if [ "$shell" = 1 ] || [ "$login" = 1 ]; then
  fl=(); [ "$login" = 1 ] && fl=(-l)
  if [ $# -gt 0 ]; then cmd=(/bin/bash "${fl[@]}" -c "$*"); else cmd=(/bin/bash "${fl[@]}"); fi
else
  cmd=("$@")
fi
[ "${#cmd[@]}" -gt 0 ] || { echo "usage: sudo [-E] [-i|-s] command [args...]" >&2; exit 1; }
[ -p "$B/req" ] || { echo "sudo: bridge not available (it only exists with the desktop opened by 'start'). Outside it: start run <command>" >&2; exit 1; }
af=/tmp/.sudo-args.$$
cleanup() { rm -f "$af" "$st/done.$$" "$st/ack.$$" "$st/int.$$" 2>/dev/null; }
trap cleanup EXIT
cleanup
( umask 077; printf '%s\0' "$PWD" "${TERM:-xterm-256color}" "${cmd[@]}" > "$af" ) || exit 1
trap 'touch "$st/int.$$" 2>/dev/null' INT TERM
# timeout: with no daemon reading the FIFO, the echo would hang forever
timeout 3 bash -c 'echo "$1" > "$2"' _ "$$" "$B/req" || { echo "sudo: the bridge is not active (use: start run <command>)" >&2; exit 1; }
n=0
while [ ! -e "$st/done.$$" ]; do
  if [ ! -e "$st/ack.$$" ]; then
    n=$((n + 1))
    if [ "$n" -gt 60 ]; then
      echo "sudo: the bridge did not answer (reopen the desktop; or use: start run <command>)" >&2
      exit 1
    fi
  fi
  sleep 0.1
done
rc=$(cat "$st/done.$$" 2>/dev/null)
case "$rc" in ''|*[!0-9]*) rc=1 ;; esac
if [ "$rc" = 126 ] || [ "$rc" = 2 ]; then
  echo "sudo: the bridge refused the request (code $rc). Last lines of $B/log:" >&2
  tail -n 5 "$B/log" >&2 2>/dev/null
fi
exit "$rc"
SUDO_EOF
  chmod 755 "$R/usr/local/lib/rootbridge-sudo"   # no setuid
}

# Everything inside the chroot (symlinks resolved there, not on the host):
#  - /usr/local/bin/sudo -> the bridge client (/usr/local/bin comes first in PATH)
#  - alternatives: /usr/bin/sudo points to the client (priority 100 > sudo-rs 50 > sudo.ws 40)
#  - removes the setuid bit of the real sudos (sudo-rs/sudo.ws) in a way that survives upgrades (statoverride),
#    so nobody triggers by mistake the setuid that DEFEX kills ("Killed")
install_bridge_sudo() {
  enter root /bin/bash -c '
ln -sf /usr/local/lib/rootbridge-sudo /usr/local/bin/sudo
update-alternatives --install /usr/bin/sudo sudo /usr/local/lib/rootbridge-sudo 100 >/dev/null 2>&1
update-alternatives --set sudo /usr/local/lib/rootbridge-sudo >/dev/null 2>&1
for f in /usr/lib/cargo/bin/sudo /usr/bin/sudo.ws; do
  [ -f "$f" ] || continue
  dpkg-statoverride --list "$f" >/dev/null 2>&1 || dpkg-statoverride --update --add root root 0755 "$f" >/dev/null 2>&1 || chmod u-s "$f"
done
true
' || info "warning: could not enable the bridge's sudo (use 'start run <cmd>')"
}

stop_bridge() {
  bp=$(cat "$R/run/bridge.pid" 2>/dev/null)
  case "$bp" in
    ''|*[!0-9]*) ;;
    *) case "$(tr '\0' ' ' 2>/dev/null < "/proc/$bp/cmdline")" in
         *ubuntu-chroot*) kill "$bp" 2>/dev/null ;;
       esac ;;
  esac
  rm -f "$R/run/bridge.pid" 2>/dev/null
  rm -rf "$BR" 2>/dev/null
  return 0
}

start_bridge() { # start_bridge <uid of the desktop user>
  stop_bridge
  rm -rf "$BR"
  mkdir -p "$BR/st" || return 1
  chmod 755 "$BR"; chmod 1777 "$BR/st"
  mkfifo "$BR/req" || return 1
  chown "$1" "$BR/req"; chmod 600 "$BR/req"
  : > "$BR/log"; chmod 644 "$BR/log"
  (
    exec 3<>"$BR/req"
    while read -r bpid <&3; do
      case "$bpid" in ''|*[!0-9]*) continue ;; esac
      echo "$(date +%T) request from pid $bpid" >> "$BR/log"
      ( enter root /usr/local/lib/rootbridge-run "$bpid" "$1" </dev/null >>"$BR/log" 2>&1 & )
    done
  ) </dev/null >/dev/null 2>&1 &
  echo $! > "$R/run/bridge.pid"
}

# ---- performance (only the kernel's sysfs: no partitions; everything reverts on reboot). OPT-IN.
GOVSAVE=$ROOT_DIR/gov.saved

perf_on() {
  : > "$GOVSAVE.tmp"
  for g in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_governor; do
    [ -w "$g" ] || continue
    grep -qw performance "${g%scaling_governor}scaling_available_governors" 2>/dev/null || continue
    old=$(cat "$g" 2>/dev/null)
    [ -n "$old" ] && [ "$old" != performance ] || continue
    echo "$g $old" >> "$GOVSAVE.tmp"
    echo performance > "$g" 2>/dev/null
  done
  [ -s "$GOVSAVE.tmp" ] && cat "$GOVSAVE.tmp" >> "$GOVSAVE"
  rm -f "$GOVSAVE.tmp"
  info "CPU governor: $(cat /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_governor 2>/dev/null | sort | uniq -c | tr -s ' ' | tr '\n' ';')"
}

perf_off() {
  [ -f "$GOVSAVE" ] || return 0
  while read -r g old; do
    case "$g" in
      /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_governor) ;;
      *) continue ;;
    esac
    [ -n "$old" ] && { echo "$old" > "$g"; } 2>/dev/null
  done < "$GOVSAVE"
  rm -f "$GOVSAVE"
  return 0
}

cmd_perf() {
  need_root perf
  case "${1:-status}" in
    on)  perf_on ;;
    off) perf_off; info "governors restored" ;;
    status)
      for d in /sys/devices/system/cpu/cpufreq/policy[0-9]*; do
        [ -r "$d/scaling_governor" ] || continue
        echo "$(basename "$d"): cpus=$(cat "$d/related_cpus" 2>/dev/null) gov=$(cat "$d/scaling_governor") cur=$(cat "$d/scaling_cur_freq" 2>/dev/null) max=$(cat "$d/scaling_max_freq" 2>/dev/null) [$(cat "$d/scaling_available_governors" 2>/dev/null)]"
      done ;;
    *) die "usage: perf on|off|status" ;;
  esac
}

cmd_desktop() {
  need_root desktop
  guard_path
  [ -x "$R/usr/bin/startxfce4" ] || die "XFCE not installed (run: su -c \"sh $0 desktop-install\")"
  u=$(cat "$ROOT_DIR/user" 2>/dev/null || echo "")
  [ -n "$u" ] && [ "$u" != root ] || die "the chroot user is not defined (run install)"
  do_mount
  write_start_desktop
  # login shells (e.g. 'start' without the desktop): same Vulkan variable; respects ~/.nogpu
  mkdir -p "$R/etc/profile.d"
  rm -f "$R/etc/profile.d/11-vulkan.sh"
  cat > "$R/etc/profile.d/11-vulkan.sh" <<'VK_EOF'
# hides llvmpipe (CPU) from Vulkan when there is a KGSL GPU (Turnip/Adreno)
if [ -e /dev/kgsl-3d0 ] && [ -e /etc/profile.d/10-kgsl.sh ] && [ ! -f "$HOME/.nogpu" ]; then
  export VK_LOADER_DRIVERS_DISABLE='*lvp*'
fi
VK_EOF
  chmod 644 "$R/etc/profile.d/11-vulkan.sh"
  clean_session

  if [ ! -x "$R/usr/bin/setxkbmap" ]; then
    info "installing x11-xkb-utils (setxkbmap, for the keyboard layout)"
    enter root /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update && apt-get -y install --no-install-recommends x11-xkb-utils xkb-data' \
      || info "warning: could not install it; the keyboard stays in the default layout"
  fi

  if [ ! -d "$R/usr/share/themes/Adwaita-dark" ] && [ ! -e "$ROOT_DIR/theme.tried" ]; then
    info "installing the Adwaita-dark theme (gnome-themes-extra)"
    : > "$ROOT_DIR/theme.tried"
    enter root /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update && apt-get -y install --no-install-recommends gnome-themes-extra' \
      || info "warning: could not install the theme; GTK3's dark mode still applies"
  fi

  audio_client
  terminal_name "$u"
  [ "$(graphics_installed)" = adreno ] || info "no Adreno 6xx, 7xx or 8xx driver in use: the processor draws everything, which is slower (docs/05)"

  # performance governor: OFF by default (opt-in: touch /data/local/ubuntu/perf)
  if [ -e "$ROOT_DIR/perf" ]; then perf_on; fi

  # sudo through the bridge (see write_bridge_files)
  uid=$(enter root /usr/bin/id -u "$u" 2>/dev/null)
  case "$uid" in
    ''|*[!0-9]*) info "warning: could not find the uid of '$u'; sudo through the bridge is off" ;;
    *) write_bridge_files
       install_bridge_sudo
       start_bridge "$uid" || info "warning: the sudo bridge did not start (use 'start run <cmd>')" ;;
  esac

  info "starting the Termux:X11 server"
  if ! start_x; then
    # the termux-x11 README asks for permissive SELinux with chroots; only if needed
    if [ "$(getenforce 2>/dev/null)" = Enforcing ]; then
      info "the X server did not start with SELinux Enforcing; trying 'setenforce 0' (lasts until the reboot)"
      setenforce 0 2>/dev/null || info "warning: setenforce 0 failed"
      start_x || { echo "--- $ROOT_DIR/x11.log:"; tail -n 20 "$ROOT_DIR/x11.log"; die "the X server did not start"; }
    else
      echo "--- $ROOT_DIR/x11.log:"; tail -n 20 "$ROOT_DIR/x11.log"
      die "the X server did not start"
    fi
  fi

  am start --user 0 -n com.termux.x11/com.termux.x11.MainActivity >/dev/null 2>&1 \
    || info "warning: could not open the Termux:X11 app; open it by hand"
  external_scale "$u"
  tablet_size

  info "XFCE as '$u'. To leave: log out in XFCE, or press Ctrl+C here. Ubuntu is unmounted by itself afterwards"
  trap 'leave_desktop; exit 130' INT TERM HUP
  enter root /bin/su -l "$u" -c /usr/local/bin/start-desktop
  info "session closed"
  leave_desktop
  trap - INT TERM HUP
}

# commands as ROOT inside the chroot (apt etc). The chroot's own sudo is killed
# by Samsung DEFEX (PED kills a process that tries to become root through setuid), so use this.
cmd_run() {
  need_root run
  guard_path
  [ -e "$R/etc/os-release" ] || die "rootfs not installed (run install)"
  do_mount
  if [ $# -gt 0 ]; then
    enter root "$@"
  else
    enter root /bin/bash -l
  fi
}

cmd_stop() {
  need_root stop
  perf_off
  stop_x
  do_umount
  if busy; then die "there are still mounts in $R (see: grep $R /proc/mounts)"; fi
  info "unmounted."
}

cmd_status() {
  grep -E " $R( |/)" /proc/mounts || echo "nothing mounted in $R"
  echo "SELinux: $(getenforce 2>/dev/null || echo '?')"
}

cmd_purge() {
  need_root purge
  guard_path
  do_umount
  busy && die "there are active mounts in $R; NOT deleting (it could reach the real /dev)"
  echo "This deletes the Ubuntu in $R, with everything inside it. Other folders of /data/local are not touched."
  printf 'Delete it? [type YES] ' 
  read -r ans
  [ "$ans" = YES ] || die "cancelled"
  rm -rf "${R:?}" "${ROOT_DIR:?}/user" "${ROOT_DIR:?}/installed" "${ROOT_DIR:?}/name.done" \
         "${ROOT_DIR:?}/theme.tried" "${ROOT_DIR:?}/x11.log" "${ROOT_DIR:?}/instalado"      # the last one: older versions
  info "rootfs removed. (Downloads that are still in $DL were kept.)"
}

# ---------------------------------------------------------------- main
cmd=${1:-help}
[ $# -gt 0 ] && shift
case $cmd in
  fetch)   cmd_fetch "$@" ;;
  check)   cmd_check "$@" ;;
  install) cmd_install "$@" ;;
  start)   cmd_start "$@" ;;
  desktop-install) cmd_desktop_install "$@" ;;
  desktop) cmd_desktop "$@" ;;
  apps)    cmd_apps "$@" ;;
  keyboard) cmd_keyboard "$@" ;;
  chrome-language) cmd_chrome_language "$@" ;;
  xfce-config) cmd_xfce_config "$@" ;;
  integration) cmd_integration "$@" ;;
  refresh)     cmd_refresh "$@" ;;
  x11-prefs) cmd_x11_prefs "$@" ;;
  office)  cmd_office "$@" ;;
  run)     cmd_run "$@" ;;
  root)    cmd_run ;;
  stop)    cmd_stop "$@" ;;
  perf)    cmd_perf "$@" ;;
  status)  cmd_status "$@" ;;
  purge)   cmd_purge "$@" ;;
  graphics) graphics ;;                 # which driver draws; used by install-all.sh
  valid-user) valid_user "${1:-}" ;;   # used by install-all.sh
  *) sed -n '2,35p' "$0" ;;
esac
