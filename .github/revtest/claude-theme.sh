#!/bin/bash
# Test only: does Claude Desktop ("follow the system") come out dark in the desktop that the scripts of this repository make?
set -u; export DEBIAN_FRONTEND=noninteractive; W=$PWD; rm -f /dev/fuse      # the chroot of the tablet has no /dev/fuse
echo "@@ packages, as desktop-install and the apps menu do"
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth x11-xserver-utils x11-utils x11-xkb-utils xkb-data xfonts-base fonts-dejavu-core adwaita-icon-theme xdg-utils libpulse0 pulseaudio-utils >/dev/null 2>&1
mkdir -p /usr/local/share/tab-chroot; cp -r config/xfce /usr/local/share/tab-chroot/xfce; cp scripts/chroot/chrome-launch /usr/local/share/tab-chroot/; cp -r office /usr/local/share/tab-chroot/office
TAB_USER=tab ASSUME_YES=1 APPS=${APPS:-chrome,claude} CHROME_LANG=pt-BR bash scripts/chroot/tab-apps apps 2>&1 | grep -E "^==>|WARN|ERROR" | tail -20
TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -2
bash office/dependencies.sh pt-BR 2>&1 | tail -1
apt-get -y -qq install --no-install-recommends xvfb xdotool imagemagick >/dev/null 2>&1
echo "@@ launcher"; dpkg -L claude-desktop | grep -E "\.desktop$|/bin/|metainfo"; for f in $(dpkg -L claude-desktop | grep "\.desktop$"); do echo "--- $f"; cat "$f"; done; ls -la /home/tab/.local/share/applications; ls -l $(dpkg -L claude-desktop | grep "/bin/") ; file -L $(dpkg -L claude-desktop | grep "/bin/" | head -1); head -c 1500 $(dpkg -L claude-desktop | grep "/bin/" | head -1) | grep -aI . | head -40
echo "@@ who provides the setting"; dpkg-query -W -f='${Package} ${Version} ${Status}\n' 'xdg-desktop-portal*' gsettings-desktop-schemas dconf-gsettings-backend dconf-service claude-desktop google-chrome-stable zapfast 2>/dev/null | grep "ok installed"
apt-cache show claude-desktop | grep -E "^(Version|Depends|Recommends|Suggests)" | head -4
cat /usr/share/xdg-desktop-portal/*portals.conf 2>/dev/null | head; ls /usr/share/xdg-desktop-portal/portals 2>/dev/null
cat > /tmp/s.sh <<'S'
P=$1; cd ~
ask() { timeout 40 gdbus call --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop --method org.freedesktop.portal.Settings.ReadOne org.freedesktop.appearance color-scheme 2>&1 | cut -c1-200; }
echo "[$P] gsettings: $(gsettings get org.gnome.desktop.interface color-scheme 2>&1)  gtk-theme: $(gsettings get org.gnome.desktop.interface gtk-theme 2>&1)  xfconf: $(xfconf-query -c xsettings -p /Net/ThemeName)"
t=$(date +%s%N); echo "[$P] portal: $(ask)  $(( ($(date +%s%N)-t)/1000000 )) ms"
printf '<title>?</title><style>body{background:#fff}@media(prefers-color-scheme:dark){body{background:#000}}</style><script>document.title="PAGE-"+(matchMedia("(prefers-color-scheme: dark)").matches?"DARK":"LIGHT")</script>' > t.html
google-chrome-stable --no-sandbox --test-type --no-first-run --password-store=basic --user-data-dir=$HOME/chr-$P file://$HOME/t.html >/dev/null 2>&1 & c=$!
sleep 14; echo "[$P] Chrome: $(xdotool search --name PAGE- getwindowname %@ 2>/dev/null | head -1)"; import -window root $P-chrome.png; kill $c; sleep 2
L=$(ls ~/.local/share/applications/*[cC]laude*.desktop /usr/share/applications/*[cC]laude*.desktop 2>/dev/null | head -1); E=$(sed -n 's/^Exec=//p' $L | head -1 | sed 's/ %[a-zA-Z]//g'); case $E in *--no-sandbox*) ;; *) E="$E --no-sandbox"; echo "[$P] (sandbox option added by the test)" ;; esac; echo "[$P] $E"
$E > claude-$P.log 2>&1 & c=$!
sleep 35; import -window root $P-claude.png
w=$(xdotool search --onlyvisible --class "[Cc]laude" 2>/dev/null | tail -1); [ -z "$w" ] || { import -window $w w.png; echo "[$P] Claude window $(identify -format '%wx%h' w.png), brightness $(convert w.png -colorspace Gray -format '%[fx:int(100*mean)]' info:)%"; }
cat ~/.config/Claude/config.json 2>/dev/null | grep -i theme
if [ "$P" = asis ] || [ "$P" = portal ]; then
  gsettings set org.gnome.desktop.interface color-scheme prefer-dark; sleep 4; echo "[$P] after gsettings, without restarting: portal $(ask)"
  [ -z "$w" ] || { import -window $w w.png; echo "[$P] Claude, still open: brightness $(convert w.png -colorspace Gray -format '%[fx:int(100*mean)]' info:)%"; import -window root $P-live.png; }
fi
kill $c; sleep 2; pkill -f /opt/google/chrome; sleep 2; ls ~/.config/dconf 2>/dev/null
grep -iE "portal|theme|dark" claude-$P.log | head -5
S
cat > /tmp/u.sh <<'U'
cd ~; export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u) DISPLAY=:9 LANG=en_US.UTF-8 LANGUAGE=en_US:en XDG_SESSION_TYPE=x11 GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1; rm -rf "$XDG_RUNTIME_DIR"; mkdir -p -m 700 "$XDG_RUNTIME_DIR"
(Xvfb :9 -screen 0 1400x900x24 >/dev/null 2>&1 &); sleep 2
timeout 240 dbus-run-session -- bash -c "startxfce4 >/dev/null 2>&1 & sleep 15; export XDG_CURRENT_DESKTOP=XFCE DESKTOP_SESSION=xfce; bash /tmp/s.sh $1; sleep 2" 2>&1 | grep -vE "dbus-daemon|WARNING|pw.conf|fuse|fallback|control socket|^$" | head -60; pkill -u tab; sleep 1; pkill -9 -u tab Xvfb
U
chmod 755 /tmp/u.sh /tmp/s.sh; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix
run() { echo "@@ $1"; sudo -u tab -H bash /tmp/u.sh $1; rm -f /tmp/.X9-lock; }
reset() { rm -rf /home/tab/.config/dconf /home/tab/.config/Claude; }
run asis; run asis2
if ! dpkg -s xdg-desktop-portal-gtk >/dev/null 2>&1; then reset; apt-get -y -qq install --no-install-recommends xdg-desktop-portal xdg-desktop-portal-gtk dconf-gsettings-backend dconf-service >/dev/null 2>&1; run portal; run portal2; fi
cd /home/tab; for f in *.png; do [ $f = w.png ] || { convert $f -resize 50% -quality 70 /tmp/${f%.png}.jpg; echo "@@@ ${f%.png}"; base64 -w 3000 /tmp/${f%.png}.jpg; echo "@@@ end"; }; done
