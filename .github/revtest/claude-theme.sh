#!/bin/bash
# Test only: the dark preference made by start-desktop, and the launcher of Claude Desktop, with the scripts as they are
set -u; export DEBIAN_FRONTEND=noninteractive; rm -f /dev/fuse; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null
echo "@@ packages"
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth x11-xserver-utils x11-utils x11-xkb-utils xkb-data xfonts-base fonts-dejavu-core adwaita-icon-theme xdg-utils libpulse0 pulseaudio-utils xvfb xdotool imagemagick >/dev/null 2>&1
mkdir -p /usr/local/share/tab-chroot; cp -r config/xfce /usr/local/share/tab-chroot/xfce; cp scripts/chroot/chrome-launch /usr/local/share/tab-chroot/
TAB_USER=tab ASSUME_YES=1 APPS=chrome,claude CHROME_LANG=pt-BR bash scripts/chroot/tab-apps apps 2>&1 | grep -E "^==>|WARN|ERROR" | tail -20
TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -1
grep -n "^Exec" /home/tab/.local/share/applications/com.anthropic.Claude.desktop; ls -l /home/tab/.local/share/applications/com.anthropic.Claude.desktop
python3 - <<'P'
s=open("scripts/ubuntu-chroot.sh").read(); a=s.index("<<'SD_EOF'\n")+10; b=s.index("\nSD_EOF\n",a); open("/usr/local/bin/start-desktop","w").write(s[a:b]+"\n")
P
chmod 755 /usr/local/bin/start-desktop; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix
cat > /tmp/in.sh <<'S'
cd ~; p=$(pgrep -n -u tab -x xfce4-panel); for v in DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR XDG_CURRENT_DESKTOP DESKTOP_SESSION DISPLAY LANG; do export "$(tr '\0' '\n' < /proc/$p/environ | grep "^$v=")"; done; export LIBGL_ALWAYS_SOFTWARE=1
echo "[$1] start-desktop ran $(( $(date +%s) - $(stat -c %Y ~/.config/autostart/keyboard.desktop) )) s ago; $XDG_CURRENT_DESKTOP; setting $(gsettings get org.gnome.desktop.interface color-scheme); portal $(timeout 40 gdbus call --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop --method org.freedesktop.portal.Settings.ReadOne org.freedesktop.appearance color-scheme 2>/dev/null); mark: $(ls ~/.config/tab-chroot/color-scheme-applied 2>/dev/null)"
if [ "$2" = claude ]; then
  E=$(sed -n 's/^Exec=//p' ~/.local/share/applications/com.anthropic.Claude.desktop | head -1 | sed 's/ %U//'); $E > claude.log 2>&1 & c=$!; sleep 35
  w=$(xdotool search --onlyvisible --class "[Cc]laude" | tail -1); import -window $w w.png; echo "[$1] $E: window $(identify -format '%wx%h' w.png), brightness $(convert w.png -colorspace Gray -format '%[fx:int(100*mean)]' info:)%"; import -window root shot-$1.png; kill $c; sleep 2
fi
[ -z "${3:-}" ] || { gsettings set org.gnome.desktop.interface color-scheme "$3"; echo "[$1] person chooses $3"; sleep 1; }
S
chmod 755 /tmp/in.sh
session() { rm -f /tmp/.X0-lock /tmp/.X11-unix/X0; Xvfb :0 -ac -screen 0 1400x900x24 >/dev/null 2>&1 & X=$!; sleep 2; sudo -u tab -H env -i HOME=/home/tab USER=tab LOGNAME=tab PATH=/usr/local/bin:/usr/bin:/bin bash /usr/local/bin/start-desktop & sleep 18; sudo -u tab -H bash /tmp/in.sh "$@" 2>&1; pkill -u tab; sleep 2; pkill -9 -u tab; kill $X; sleep 1; }
echo "@@ first start"; session first no default
echo "@@ second start: the choice of the person stays"; session second no
echo "@@ new user settings with a light theme"; rm -rf /home/tab/.config/dconf /home/tab/.config/tab-chroot/color-scheme-applied; sed -i 's/value="Adwaita-dark"/value="Adwaita"/' /home/tab/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml; session light no
cd /home/tab; for f in shot-*.png; do convert $f -resize 50% -quality 70 /tmp/${f%.png}.jpg; echo "@@@ ${f%.png}"; base64 -w 3000 /tmp/${f%.png}.jpg; echo "@@@ end"; done
echo "@@ back to the dark theme, never applied"; sed -i 's/value="Adwaita"/value="Adwaita-dark"/' /home/tab/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml; session dark claude
