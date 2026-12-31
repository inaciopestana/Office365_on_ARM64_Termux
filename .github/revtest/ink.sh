#!/bin/bash
# Test only: Inkscape on a desktop like the tablet's (2560x1600, 150%), with several sizes
export DEBIAN_FRONTEND=noninteractive; W=$PWD; rm -f /dev/fuse; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null; S=/usr/local/share/tab-chroot; mkdir -p $S; cp -r config/xfce $S/xfce; cp scripts/chroot/tab-theme scripts/chroot/chrome-launch scripts/chroot/inkscape-launch scripts/chroot/inkscape-scale/inkscape-scale.so $S/
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth x11-xserver-utils x11-utils x11-xkb-utils xkb-data fonts-dejavu-core adwaita-icon-theme gnome-themes-extra xvfb xdotool imagemagick procps papirus-icon-theme gsettings-desktop-schemas dconf-gsettings-backend libglib2.0-bin >/tmp/apt.log 2>&1 || tail -3 /tmp/apt.log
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
xdotool key ctrl+shift+l; sleep 3; import -window root $name-L.png; xdotool key ctrl+shift+a; sleep 3; import -window root $name-A.png; xdotool key alt+l; sleep 2; import -window root $name-M.png; xdotool key Escape Escape; xdotool key ctrl+shift+p; sleep 4; import -window root $name-P.png; echo "$name: $(xdotool getwindowname $w) memory $(ps -C inkscape -o rss= | tail -1)"; grep -v "ocale\|^$" $name.log | head -5; pkill -x inkscape; sleep 2; }
echo '<svg xmlns="http://www.w3.org/2000/svg" width="210mm" height="297mm" viewBox="0 0 210 297"><g id="Camada" ><rect x="30" y="40" width="80" height="60" fill="#3584e4"/><circle cx="130" cy="150" r="40" fill="#e01b24"/></g></svg>' > d.svg
export PATH=/usr/local/bin:/usr/bin:/bin; pref 16 100; inkscape-scale; shot l125 ""; for s in 150 200; do inkscape-scale $s; shot l$s ""; done; inkscape-scale 9; inkscape-scale off; inkscape-scale; shot now ""; inkscape-scale 125
echo "@@ command line"; time inkscape d.svg --export-type=png --export-filename=out.png 2>&1 | grep -v "ocale\|^$"; identify out.png; env -u DISPLAY inkscape --version; for m in image/svg+xml application/pdf image/png image/jpeg application/postscript; do echo "$m: $(gio mime $m | head -1)"; done; ls -R ~/.cache/tab-chroot | head -8; grep -m1 "^Directories" ~/.cache/tab-chroot/inkscape/icons/Papirus/index.theme | tr , "\n" | grep symbolic | cut -d/ -f1,2 | sort | uniq -c
S
cat > /tmp/u.sh <<'U'
cd ~; export HOME=/home/tab XDG_RUNTIME_DIR=/tmp/runtime-x DISPLAY=:9 LANG=en_US.UTF-8 XDG_SESSION_TYPE=x11 GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1; mkdir -p -m 700 $XDG_RUNTIME_DIR; Xvfb :9 -screen 0 2560x1600x24 >/dev/null 2>&1 & X=$!; sleep 2
timeout 400 dbus-run-session -- bash -c "startxfce4 >/dev/null 2>&1 & sleep 12; bash /tmp/s.sh"; kill $X
U
chmod 755 /tmp/*.sh; date +%T; TAB_USER=tab ASSUME_YES=1 KB=br APPS=inkscape bash scripts/chroot/tab-apps apps 2>&1 | grep -E "^==>|WARN|^E:"; date +%T; ls -l /usr/local/bin; dpkg-query -W inkscape
echo "@@ launcher"; grep -E "^(Exec|TryExec|DBus|MimeType|StartupWMClass)" /usr/share/applications/org.inkscape.Inkscape.desktop | cut -c1-600
echo "@@ extensions"; cd /usr/share/inkscape/extensions; ok=0; for f in *.py; do sudo -u tab env PYTHONPATH=/usr/share/inkscape/extensions PYTHONDONTWRITEBYTECODE=1 python3 -c "import importlib,sys; importlib.import_module('${f%.py}')" >/tmp/e 2>&1 && ok=$((ok+1)) || echo "$f: $(tail -1 /tmp/e | cut -c1-120)"; done | sort | awk -F': ' '{a[$2": "$3]=a[$2": "$3]" "$1} END{for(k in a) print k":"substr(a[k],1,160)}'; cd $W
mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix; sudo -u tab -H bash /tmp/u.sh 2>&1 | grep -vE "dbus-daemon|xfconfd|^$" | head -70
cd /home/tab; for f in now l125 l150 l200; do convert $f.png -resize 1600x -quality 80 /tmp/$f.jpg; convert \( $f.png -crop 640x800+1920+130 +repage \) \( $f-L.png -crop 640x800+1920+130 +repage \) \( $f-A.png -crop 640x800+1920+130 +repage \) \( $f-M.png -crop 640x800+100+60 +repage \) +append -quality 80 /tmp/$f-p.jpg; convert $f-P.png -resize 1500x -quality 80 /tmp/$f.jpg; convert $f-M.png -crop 700x900+100+30 +repage -quality 82 /tmp/$f-t.jpg; for x in $f $f-p $f-t; do echo "@@@ $x"; base64 -w 3000 /tmp/$x.jpg; echo "@@@ end"; done; done
