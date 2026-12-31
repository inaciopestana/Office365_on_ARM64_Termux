#!/bin/bash
# Test only: Inkscape on a desktop like the tablet's (2560x1600, 150%), with several sizes
export DEBIAN_FRONTEND=noninteractive; W=$PWD; rm -f /dev/fuse; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null; S=/usr/local/share/tab-chroot; mkdir -p $S; cp -r config/xfce $S/xfce; cp scripts/chroot/tab-theme $S/
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth x11-xserver-utils x11-utils x11-xkb-utils xkb-data fonts-dejavu-core adwaita-icon-theme gnome-themes-extra xvfb xdotool imagemagick inkscape procps gsettings-desktop-schemas dconf-gsettings-backend libglib2.0-bin >/tmp/apt.log 2>&1 || tail -3 /tmp/apt.log
TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -1
cat > /tmp/s.sh <<'S'
cd ~; pref() { mkdir -p ~/.config/inkscape; cat > ~/.config/inkscape/preferences.xml <<EOF
<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<inkscape xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape" xmlns:sodipodi="http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd" version="1">
<group id="options"><group id="boot" enabled="0" shown="1" mode="1"/></group>
<group id="toolbox"><group id="tools" iconsize="$1"/><group id="controlbars" iconsize="$1"/></group>
<group id="theme" fontscale="$2"/>
</inkscape>
EOF
}
shot() { name=$1; ( $2 inkscape ~/d.svg > $name.log 2>&1 & ); for i in $(seq 40); do w=$(xdotool search --onlyvisible --class inkscape 2>/dev/null | tail -1); [ -n "$w" ] && break; sleep 1; done; sleep 9; w=$(xdotool search --onlyvisible --name Inkscape | tail -1); [ -n "$w" ] || { echo "$name: no window"; head -12 $name.log; return; }
xdotool windowactivate $w; sleep 1; xdotool windowsize $w 2560 1540; xdotool windowmove $w 0 0; sleep 3; xdotool key ctrl+shift+l; sleep 2; xdotool key ctrl+shift+a; sleep 2; xdotool key ctrl+shift+f; sleep 2; xdotool mousemove 900 500 click 1; sleep 2; import -window root $name.png
xdotool key ctrl+shift+l; sleep 3; import -window root $name-L.png; xdotool key ctrl+shift+a; sleep 3; import -window root $name-A.png; xdotool key alt+l; sleep 2; import -window root $name-M.png; xdotool key Escape Escape; echo "$name: $(xdotool getwindowname $w) memory $(ps -C inkscape -o rss= | tail -1)"; grep -v "ocale\|^$" $name.log | head -5; pkill -x inkscape; sleep 2; }
echo '<svg xmlns="http://www.w3.org/2000/svg" width="210mm" height="297mm" viewBox="0 0 210 297"><g id="Camada" ><rect x="30" y="40" width="80" height="60" fill="#3584e4"/><circle cx="130" cy="150" r="40" fill="#e01b24"/></g></svg>' > d.svg
F=/tmp/inkscape-scale.so; pref 16 100; shot now ""; shot l125 "env GDK_DPI_SCALE=0.83333 ICON_SCALE=125 LD_PRELOAD=$F"; shot l150 "env ICON_SCALE=150 LD_PRELOAD=$F"
S
cat > /tmp/u.sh <<'U'
cd ~; export HOME=/home/tab XDG_RUNTIME_DIR=/tmp/runtime-x DISPLAY=:9 LANG=en_US.UTF-8 XDG_SESSION_TYPE=x11 GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1; mkdir -p -m 700 $XDG_RUNTIME_DIR; Xvfb :9 -screen 0 2560x1600x24 >/dev/null 2>&1 & X=$!; sleep 2
timeout 400 dbus-run-session -- bash -c "startxfce4 >/dev/null 2>&1 & sleep 12; bash /tmp/s.sh"; kill $X
U
cp scripts/chroot/inkscape-scale/inkscape-scale.so /tmp/; chmod 644 /tmp/inkscape-scale.so; chmod 755 /tmp/*.sh
apt-get -y -qq install binutils >/dev/null 2>&1; L=/usr/lib/aarch64-linux-gnu; for n in document-new document-open document-save go-up go-down edit-delete edit-copy tool-spray draw-cuboid list-add; do echo "$n: $(find /usr/share/icons /usr/share/inkscape/icons -name "$n*" | sed 's|/usr/share/||' | grep -v Papirus-Light | tr '\n' ' ' | cut -c1-500)"; done; echo "inside GTK, through the table: $(objdump -R $L/libgtk-3.so.0 | grep -E "gtk_icon_size_lookup|gtk_image_set_pixel_size")"; echo "gtkmm: $(objdump -R $L/libgtkmm-3.0.so.1 | grep -cE "gtk_icon_size_lookup$|gtk_image_set_pixel_size")"
grep -vE "^#|^$" /usr/share/inkscape/icons/multicolor/index.theme | head -60; ls /usr/share/inkscape/icons /usr/share/inkscape/icons/multicolor; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix; sudo -u tab -H bash /tmp/u.sh 2>&1 | grep -vE "dbus-daemon|xfconfd|^$" | head -40
cd /home/tab; for f in now l125 l150; do convert $f.png -resize 1600x -quality 80 /tmp/$f.jpg; convert \( $f.png -crop 640x800+1920+130 +repage \) \( $f-L.png -crop 640x800+1920+130 +repage \) \( $f-A.png -crop 640x800+1920+130 +repage \) \( $f-M.png -crop 640x800+100+60 +repage \) +append -quality 80 /tmp/$f-p.jpg; convert $f.png -crop 1500x700+0+0 +repage -quality 82 /tmp/$f-t.jpg; for x in $f $f-p $f-t; do echo "@@@ $x"; base64 -w 3000 /tmp/$x.jpg; echo "@@@ end"; done; done
