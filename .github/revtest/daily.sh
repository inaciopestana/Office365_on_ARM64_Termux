#!/bin/bash
# Test only: the whole installation in a simulated Termux with root. "$1": before | adreno | software
set -u; export DEBIAN_FRONTEND=noninteractive; CASE=$1; W=$PWD
apt-get -y -qq install --no-install-recommends curl tar unzip busybox-static mksh xvfb x11-utils x11-apps imagemagick sudo procps kmod dbus-x11 xz-utils >/dev/null 2>&1
P=/data/data/com.termux/files; mkdir -p $P/usr/bin $P/home /system/bin /data/local /data/media/0 /storage/emulated/0
useradd -M -d $P/home -s /bin/bash termux; echo 'termux ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/termux
ln -s /usr/bin/busybox $P/usr/bin/busybox; ln -s /usr/bin/tar $P/usr/bin/tar; ln -s /bin/mksh /system/bin/sh
f() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod 755 "$1"; }
f $P/usr/bin/su '[ "$1" = -c ] && shift; exec sudo -n env -u TAB_NAME PATH=/system/bin:/usr/sbin:/usr/bin:/sbin:/bin /system/bin/sh -c "$1"'
f $P/usr/bin/pulseaudio 'exit 0'; f /system/bin/getprop 'NAME="SM-X710"; ZONE=America/Sao_Paulo; [ -e /dev/kgsl-3d0 ] || { NAME="Pixel 9 Pro"; ZONE=Europe/Lisbon; }; case $1 in ro.product.model) echo "$NAME" ;; persist.sys.timezone) echo "$ZONE" ;; esac'
f /system/bin/pm 'echo package:/data/app/x11.apk'; f /system/bin/am 'exit 0'; f /system/bin/getenforce 'echo Permissive'; f /system/bin/appops 'exit 0'; f /system/bin/settings 'exit 0'
f /system/bin/app_process 'mkdir -p /tmp/.X11-unix; mount --bind "$TMPDIR/.X11-unix" /tmp/.X11-unix; exec Xvfb :0 -ac -screen 0 1600x1000x24'
[ $CASE = software ] || : > /dev/kgsl-3d0
if [ $CASE = before ]; then git config --global --add safe.directory "$W"; git fetch -q --depth 1 origin main; mkdir -p $P/home/repo; git archive FETCH_HEAD | tar -x -C $P/home/repo; echo "main is $(git rev-parse --short FETCH_HEAD)"
else mkdir -p $P/home/repo; cp -r "$W"/. $P/home/repo/; fi
chown -R termux $P
echo "@@ files"; echo "case $CASE"
sudo -u termux -H env -i HOME=$P/home PREFIX=$P/usr PATH=$P/usr/bin:/usr/bin:/bin TERM=xterm UBUNTU_USER=maria UBUNTU_PASS=segredo OFFICE_APPS=none APPS=docklike,papirus,thunar OFFICE_LANG=en-US KB=us NO_START=1 sh $P/home/repo/scripts/termux/install-all.sh < /dev/null > /tmp/inst.log 2>&1; echo "install-all exit $?"
grep -aE "^####|^Graphics|^  +draws|^==> (installing|done|installed|using)|STOPPED|ERROR|warning|Done|hold" /tmp/inst.log | grep -v "update-alternatives\|internal storage" | cut -c1-200; [ -e /data/local/ubuntu/installed ] || tail -20 /tmp/inst.log
R=/data/local/ubuntu/rootfs; S=$P/home/ubuntu-chroot.sh; root() { $P/usr/bin/su -c "$1"; }
echo "-- what decides"; ls $R/etc/profile.d | tr '\n' ' '; echo; cat $R/etc/environment; cat $R/etc/hostname $R/etc/timezone; readlink $R/etc/localtime; chroot $R apt-mark showhold | tr '\n' ' '; echo; ls $R/usr/lib/aarch64-linux-gnu | grep libgallium | tr '\n' ' '; echo; root "sh $S check" 2>&1 | grep -iE "graphics|mesa|kgsl"; ls $P/home/ubuntu-dl 2>&1
if [ $CASE != software ]; then
  # every file of the installed Ubuntu, except what changes by itself
  ( cd $R; find . -xdev \( -path ./var/log -o -path ./var/cache -o -path ./var/lib/apt -o -path ./proc -o -path ./sys -o -path ./dev -o -path ./tmp -o -path ./run \) -prune -o -type f -print0 | sort -z | xargs -0 sha256sum ) | grep -vE "machine-id|/etc/shadow|ld.so.cache|__pycache__|ssl/|\.pyc|icon-theme.cache" > /tmp/list.txt; wc -l < /tmp/list.txt; echo "@@@LIST"; xz -9 < /tmp/list.txt | base64 -w 3000 | sed 's/^/LIST /'; echo "@@@LISTEND"
  cp $R/usr/bin/startxfce4 /tmp/keep; printf '#!/bin/sh\nenv | sort > /home/maria/env.txt\n' > $R/usr/bin/startxfce4
  timeout 90 $P/usr/bin/su -c "sh $S desktop" < /dev/null > /tmp/d.log 2>&1; grep -vE "WARN|^$" /tmp/d.log | tail -15
  echo "-- session"; grep -vE "DBUS|^_|PWD|SHLVL" $R/home/maria/env.txt; grep graphics $R/home/maria/.desktop.log
else
  $P/usr/bin/su -c "sh $S desktop" < /dev/null > /tmp/d.log 2>&1 & sleep 35
  cat > $R/tmp/look.sh <<'L'
p=$(pgrep -u maria -x xfce4-panel | head -1); tr '\0' '\n' < /proc/$p/environ | grep -E "MESA|TU_|LIBGL|VK_|DISPLAY|DBUS" > /tmp/e; set -a; . /tmp/e; set +a
if [ "$1" = menu ]; then xfce4-popup-applicationsmenu; else xdotool key Escape; sleep 1; xfce4-session-logout & sleep 4; fi
L
  chroot $R apt-get -y -qq install xdotool >/dev/null 2>&1
  chroot $R su - maria -c "bash /tmp/look.sh menu" 2>/dev/null; sleep 3; DISPLAY=:0 import -window root /tmp/menu.png
  chroot $R su - maria -c "bash /tmp/look.sh dialog" 2>/dev/null & sleep 7; DISPLAY=:0 import -window root /tmp/dialog.png
  grep -hE "^(Name|Exec)=" $R/usr/share/applications/xfce4-session-logout.desktop
  T0=$(date +%s); chroot $R su - maria -c 'set -a; . /tmp/e; set +a; xdotool key Return'; for i in $(seq 40); do grep -q "closed and unmounted" /tmp/d.log && break; sleep 1; done; echo "closed $(( $(date +%s) - T0 )) s after Enter"
  echo "-- what Termux shows"; cat /tmp/d.log; echo "-- mounts left: $(grep -c /data/local/ubuntu /proc/mounts)"
  for n in menu dialog; do convert /tmp/$n.png -quality 80 -resize 1100x /tmp/$n.jpg; echo "@@@ $n"; base64 -w 3000 /tmp/$n.jpg; echo "@@@ end"; done
fi
exit 0
