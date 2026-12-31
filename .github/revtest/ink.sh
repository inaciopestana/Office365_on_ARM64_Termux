#!/bin/bash
# Test only: real 100% against 150% drawn smaller, as a display of 1600x900 would show it
export DEBIAN_FRONTEND=noninteractive; W=$PWD; rm -f /dev/fuse; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null; S=/usr/local/share/tab-chroot; mkdir -p $S; cp -r config/xfce $S/xfce
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal mousepad thunar dbus-x11 xauth x11-xserver-utils x11-utils x11-xkb-utils xkb-data fonts-dejavu-core adwaita-icon-theme gnome-themes-extra papirus-icon-theme xvfb xdotool imagemagick procps gsettings-desktop-schemas dconf-gsettings-backend libglib2.0-bin >/tmp/apt.log 2>&1 || tail -3 /tmp/apt.log
cat > /tmp/s.sh <<'S'
cd ~; (thunar ~ >/dev/null 2>&1 &); (mousepad ~/t.txt >/dev/null 2>&1 &); sleep 7; f=$1; w=$(xdotool search --onlyvisible --class mousepad | tail -1); xdotool windowmove $w $((40*f/100)) $((40*f/100)); xdotool windowsize $w $((760*f/100)) $((560*f/100)); w=$(xdotool search --onlyvisible --class thunar | tail -1); xdotool windowmove $w $((820*f/100)) $((40*f/100)); xdotool windowsize $w $((740*f/100)) $((560*f/100)); sleep 3; import -window root ~/s$f.png; thunar -q
S
cat > /tmp/u.sh <<'U'
cd ~; export HOME=/home/tab XDG_RUNTIME_DIR=/tmp/runtime-x DISPLAY=:9 LANG=C.UTF-8 XDG_SESSION_TYPE=x11 GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1; mkdir -p -m 700 $XDG_RUNTIME_DIR; Xvfb :9 -screen 0 $2x24 >/dev/null 2>&1 & X=$!; sleep 2
timeout 100 dbus-run-session -- bash -c "startxfce4 >/dev/null 2>&1 & sleep 10; bash /tmp/s.sh $1"; kill $X; sleep 1; pkill xfconfd
U
printf 'O tablet fica como está, e a segunda tela em 100%%.\nABCDEFGHIJKLM nopqrstuvwxyz 0123456789\nif (x > 10) { return x * 2; }  // comentário\nLorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor\nincididunt ut labore et dolore magna aliqua.\n' > /home/tab/t.txt; mkdir -p /home/tab/Documentos /home/tab/Imagens; chown -R tab: /home/tab; chmod 755 /tmp/*.sh; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix
for c in "100 1600x900 96" "150 2400x1350 144"; do set -- $c; pkill -u tab; sleep 1; TAB_USER=tab ASSUME_YES=1 XFCE_DPI=$3 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -1; sudo -u tab -H bash /tmp/u.sh $1 $2 2>&1 | grep -vE "dbus-daemon|xfconfd|^$" | head; done
cd /home/tab; convert s150.png -interpolate bilinear -interpolative-resize 1600x900! gl.png; convert s150.png -filter triangle -resize 1600x900! area.png; convert s150.png -filter Lanczos -resize 1600x900! lan.png
for f in s100 gl area lan; do convert $f.png -crop 800x330+20+20 +repage -scale 200% -quality 90 /tmp/$f.jpg; echo "@@@ $f"; base64 -w 3000 /tmp/$f.jpg; echo "@@@ end"; done; convert s100.png -quality 80 /tmp/full100.jpg; convert gl.png -quality 80 /tmp/fullgl.jpg; for f in full100 fullgl; do echo "@@@ $f"; base64 -w 3000 /tmp/$f.jpg; echo "@@@ end"; done
