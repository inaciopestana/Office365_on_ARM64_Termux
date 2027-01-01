#!/bin/bash
# Test only: the whole installation in a simulated Termux with root, with all the programs. "$1": old = the published version first, then this one | new = only this one
set -u; export DEBIAN_FRONTEND=noninteractive; CASE=$1; W=$PWD
apt-get -y -qq install --no-install-recommends curl tar unzip busybox-static mksh xvfb x11-utils x11-apps imagemagick sudo procps kmod dbus-x11 xz-utils >/dev/null 2>&1
P=/data/data/com.termux/files; mkdir -p $P/usr/bin $P/home /system/bin /data/local /data/media/0 /storage/emulated/0
useradd -M -d $P/home -s /bin/bash termux; echo 'termux ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/termux
ln -s /usr/bin/busybox $P/usr/bin/busybox; ln -s /usr/bin/tar $P/usr/bin/tar; ln -s /bin/mksh /system/bin/sh
f() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod 755 "$1"; }
f $P/usr/bin/su '[ "$1" = -c ] && shift; exec sudo -n env -u TAB_NAME PATH=/system/bin:/usr/sbin:/usr/bin:/sbin:/bin /system/bin/sh -c "$1"'
f $P/usr/bin/pulseaudio 'exit 0'; f /system/bin/getprop 'NAME="SM-X710"; ZONE=America/Sao_Paulo; [ -e /dev/kgsl-3d0 ] || { NAME="Pixel 9 Pro"; ZONE=Europe/Lisbon; }; case $1 in ro.product.model) echo "$NAME" ;; persist.sys.timezone) echo "$ZONE" ;; esac'
f /system/bin/pm 'echo package:/data/app/x11.apk'; f /system/bin/am 'echo "$*" >> /tmp/am.log; echo "Broadcast completed: result=2, data=Done"'; f /system/bin/wm 'echo "Physical size: 1000x1600"'; f /system/bin/getenforce 'echo Permissive'; f /system/bin/appops 'exit 0'; f /system/bin/settings 'exit 0'
f /system/bin/app_process 'mkdir -p /tmp/.X11-unix; mount --bind "$TMPDIR/.X11-unix" /tmp/.X11-unix; exec Xvfb :0 -ac -screen 0 1600x1000x24'
git config --global --add safe.directory "$W"
put() { rm -rf "${P:?}/home/repo"; mkdir -p $P/home/repo; if [ "$1" = old ]; then git fetch -q --depth 1 origin main; git archive FETCH_HEAD | tar -x -C $P/home/repo; echo "main is $(git rev-parse --short FETCH_HEAD)"; else for d in office scripts docs config README.md setup.sh mesa apk patches scrcpy termux-va; do [ ! -e "$W/$d" ] || cp -r "$W/$d" $P/home/repo/; done; fi; chown -R termux $P; }
R=/data/local/ubuntu/rootfs; S=$P/home/ubuntu-chroot.sh
inst() { date +%T; sudo -u termux -H env -i HOME=$P/home PREFIX=$P/usr PATH=$P/usr/bin:/usr/bin:/bin TERM=xterm UBUNTU_USER=maria UBUNTU_PASS=segredo OFFICE_APPS=none APPS=all OFFICE_LANG=en-US KB=us NO_START=1 ${X11C:+X11_CHOICE=$X11C} sh $P/home/repo/scripts/termux/install-all.sh < /dev/null > /tmp/inst.log 2>&1; echo "install-all exit $? $(date +%T)"
  grep -aE "^####|^==> (installing|done|installed|---|apps|Pdf|dark|selected)|STOPPED|ERROR|WARN|warning:|^E:|^W:" /tmp/inst.log | grep -v "update-alternatives\|internal storage" | cut -c1-170; }
twoscreens() { printf '#!/bin/sh\n/usr/bin/xrandr "$@" | sed "s/^screen connected/builtin connected/"; [ $# != 0 ] || echo "external disconnected (normal left)"\n' > $R/usr/local/bin/xrandr; chmod 755 $R/usr/local/bin/xrandr; }
session() { # session <script run as the user inside the open desktop>
  [ ! -d $R/usr/local/bin ] || twoscreens; timeout -k 5 300 $P/usr/bin/su -c "sh $S desktop" < /dev/null > /tmp/d.log 2>&1 & sleep 32; sleep 12; cp /tmp/look.sh $R/tmp/look.sh
  chroot $R timeout -k 5 210 su - maria -c "bash /tmp/look.sh" > /tmp/look.txt 2>&1; cat /tmp/look.txt; chroot $R su - maria -c 'set -a; . /tmp/e; set +a; timeout 20 xfce4-session-logout --logout' >/dev/null 2>&1; sleep 14; tail -2 /tmp/d.log; pkill -x Xvfb; sleep 1; find / -xdev -name '.X0-lock' -o -xdev -name X0 -type s 2>/dev/null | while read -r x; do echo "(harness) left: $x"; unlink "$x"; done; grep -c /data/local/ubuntu /proc/mounts; }
cat > /tmp/look.sh <<'L'
p=$(pgrep -n -u maria -x xfce4-panel); tr '\0' '\n' < /proc/$p/environ | grep -E "^(LIBGL|DISPLAY|DBUS_SESSION_BUS_ADDRESS|XDG_[A-Z_]*|LANG)=" | sed 's/=\(.*\)/="\1"/' > /tmp/e; set -a; . /tmp/e; set +a
now() { echo "  $1: theme $(xfconf-query -c xsettings -p /Net/ThemeName), color-scheme $(gsettings get org.gnome.desktop.interface color-scheme), $(grep -o 'gtk-app.*' ~/.config/gtk-3.0/settings.ini)"; }
now "open"; echo "  tab-theme: $(pgrep -af 'local/bin/tab-theme' | head -1)"
if [ -x /usr/local/bin/tab-theme ]; then xfconf-query -c xsettings -p /Net/ThemeName -s Adwaita; sleep 2; now "light chosen"; thunar >/dev/null 2>&1 & sleep 6; import -window root ~/light.png; xfconf-query -c xsettings -p /Net/ThemeName -s Adwaita-dark; sleep 2; now "dark chosen"; import -window root ~/dark.png; thunar -q
  echo "  PDF opens with: $(gio mime application/pdf | head -1)"
  echo "  SVG opens with: $(gio mime image/svg+xml | head -1)"; inkscape-scale
  (inkscape >/tmp/ik.log 2>&1 &) ; sleep 25; import -window root ~/inkscape.png; p=$(pgrep -n -x inkscape); echo "  Inkscape: windows $(xdotool search --onlyvisible --class inkscape | wc -l), library $(grep -c inkscape-scale.so /proc/$p/maps), $(xargs -0 -n1 < /proc/$p/environ 2>/dev/null | grep -aE "^(GDK_DPI|ICON_SC)" | paste -sd" ")"; pkill -x inkscape
fi
if [ -x /usr/local/bin/tab-second-screen ]; then echo "  second screen: $(pgrep -af 'tab-second-screen watch' | head -1); $(tab-second-screen); state $(cat ~/.config/tab-chroot/second-panel)"; grep -c '"external"' ~/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml; xfconf-query -c xfce4-desktop -lv | grep last-image; pgrep -c -x xprop; fi
p=$(pgrep -n -u maria -x xfwm4); echo "  xfwm4: $(tr '\\0' ' ' < /proc/$p/cmdline), library $(grep -c xfwm4-icons.so /proc/$p/maps), $(pgrep -c -x xfwm4) running"; (rstudio >/tmp/rsl.log 2>&1 &); (xmessage -name inkscape -title inkscape -geometry 500x120+900+60 "no icon" >/dev/null 2>&1 &); sleep 22; import -window root ~/title.png; echo "  windows: $(xdotool search --onlyvisible --class rstudio | wc -l) of RStudio"; pkill -x xmessage; pkill -x rstudio
echo "  R: $(grep -h NoDisplay /usr/local/share/applications/R.desktop), $(command -v R)"
L
curl -fsSL https://codeload.github.com/markokr/rarfile/tar.gz/refs/heads/master | tar -xz -C /tmp; ls /tmp/rarfile-master/test/files | grep rar5 | head -30 | tr '\n' ' '
apt-get -y -qq install --no-install-recommends imagemagick x11-apps >/dev/null 2>&1
if [ $CASE = old ]; then echo "@@ the published version"; put old; inst; session; : ; fi
echo "@@ this version"; put new; inst
F=/tmp/rarfile-master/test/files; cp $F/rar5-solid.rar $R/tmp/t.rar; cp $F/rar3-solid.rar $R/tmp/t3.rar; cp $F/rar5-crc.rar $R/tmp/tn.rar; chmod 644 $R/tmp/t*.rar; chroot $R apt-get -y -qq install --no-install-recommends imagemagick xdotool x11-apps >/dev/null 2>&1; df -m $R | tail -1; du -xsm $R | cut -f1
chroot $R su - maria -c "Rscript -e 'cat(getOption(\"repos\"), \"\\n\")'"; echo "-- what is there"; chroot $R dpkg-query -W -f='${Package} ${Version}\n' 7zip 7zip-rar pdfcraft inkscape r-base r-base-dev rstudio python3 wmctrl google-chrome-stable claude-desktop zapfast audacious; ls $R/etc/apt/sources.list.d $R/usr/local/share/tab-chroot | tr '\n' ' '; echo; chroot $R apt-mark showhold | tr '\n' ' '; echo
session
echo "@@ once more, with the app"; export X11C=nopinch; inst; grep -aiE "Termux:X11|sha|apk" /tmp/inst.log | head; ls -la /data/local/ubuntu/rootfs/home/maria/.config/xfce4/xfconf/xfce-perchannel-xml | grep panel
for f in inkscape title; do [ ! -f $R/home/maria/$f.png ] || { convert $R/home/maria/$f.png -resize 900x -quality 75 /tmp/$f.jpg; echo "@@@ $f"; base64 -w 3000 /tmp/$f.jpg; echo "@@@ end"; }; done
true
ls -l /data/local/ubuntu/rootfs/etc/xdg/autostart | grep tab-; ls /data/local/ubuntu/rootfs/usr/local/share/tab-chroot | grep integration; echo "-- told to the app"; grep -a externalScale /tmp/am.log; cat /data/local/ubuntu/external.scale 2>/dev/null; true

echo "@@ start start"; sudo -u termux -H env -i HOME=$P/home PREFIX=$P/usr PATH=$P/usr/bin:/usr/bin:/bin TERM=xterm /bin/sh $P/usr/bin/start start <<< 'echo "I am $(id -un) in $PWD"; exit' 2>&1 | tail -4; cat /data/local/ubuntu/rootfs/usr/local/share/tab-chroot/tablet-size; true
