#!/bin/bash
# Test only: do open programs get the file icons at once? And the large sizes
set -u; export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq --no-install-recommends xvfb dbus-x11 xfce4-panel xfce4-settings xfwm4 xfdesktop4 xfconf thunar papirus-icon-theme adwaita-icon-theme shared-mime-info librsvg2-common imagemagick xdotool x11-utils fonts-dejavu-core procps xz-utils bubblewrap at-spi2-core python3 >/dev/null 2>&1
mkdir -p /tmp/fo; tar -C /tmp/fo -xJf .github/revtest/fake-office.tar.xz; cp -r office /home/tab/office; chmod -R a+rX /tmp/fo; chown -R tab: /home/tab; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
cat > /tmp/u.sh <<'U'
cd ~; export XDG_CURRENT_DESKTOP=XFCE DISPLAY=:9 XDG_RUNTIME_DIR=$HOME/run; mkdir -p -m 700 run Desktop f
(Xvfb :9 -screen 0 1280x800x24 >/dev/null 2>&1 &); sleep 2
cat > s.sh <<'S'
xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s Papirus; xfsettingsd & sleep 1; xfwm4 & sleep 2
for e in doc docx xls xlsx ppt pptx docm ppsx; do echo x > f/a.$e; echo x > Desktop/a.$e; done
xfdesktop & sleep 3; thunar --daemon & sleep 2; thunar f & sleep 5; import -window root a.png
python3 - <<'P'
import sys; sys.path.insert(0,"/home/tab/office"); sys.dont_write_bytecode=True
import office365 as o
o.P="/tmp/fo"; o.ROOT=o.P+"/drive_c/Program Files/Microsoft Office/root"; o.file_icons()
P
sleep 5; import -window root b.png; xfconf-query -c xsettings -p /Net/IconThemeName
xfconf-query -c thunar -p /last-icon-view-zoom-level -n -t string -s THUNAR_ZOOM_LEVEL_300_PERCENT; thunar -q; sleep 2; thunar f & sleep 6; import -window root c.png
S
dbus-run-session -- bash s.sh 2>&1 | grep -v "dbind\|dbus-daemon\|^$" | head -60
for f in a b c; do convert $f.png -quality 80 $f.jpg; echo "@@@ $f"; base64 -w 3000 $f.jpg; echo "@@@ end"; done
U
chmod 755 /tmp/u.sh; sudo -u tab -H bash /tmp/u.sh
