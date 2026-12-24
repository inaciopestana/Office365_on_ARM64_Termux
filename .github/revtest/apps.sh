#!/bin/bash
# Test only: ZapFast from its repository, links in Chrome and the icons of Office files, on Ubuntu 26.04 arm64
set -u; export DEBIAN_FRONTEND=noninteractive; W=$PWD
apt-get install -y -qq --no-install-recommends xvfb dbus-x11 xfce4-panel xfce4-session xfwm4 xfdesktop4 xfce4-helpers xfconf thunar papirus-icon-theme adwaita-icon-theme shared-mime-info librsvg2-common imagemagick xdotool x11-utils xdg-utils libgl1-mesa-dri fonts-dejavu-core gnome-keyring libsecret-tools procps xz-utils bubblewrap at-spi2-core >/dev/null 2>&1
install -m 755 scripts/chroot/tab-apps /usr/local/bin/tab-apps; install -D -m 755 scripts/chroot/chrome-launch /usr/local/share/tab-chroot/chrome-launch; install -m 755 scripts/chroot/tab-session-init /usr/local/bin/
TAB_USER=tab ASSUME_YES=1 APPS=chrome,zapfast CHROME_LANG=pt-BR KB=br bash /usr/local/bin/tab-apps apps 2>&1 | tail -25
echo "@@ sources"; cat /etc/apt/sources.list.d/plenty.sources; dpkg-query -W zapfast; ls -l /usr/share/applications/zapfast.desktop
echo "@@ again (nothing twice)"; TAB_USER=tab ASSUME_YES=1 APPS=zapfast bash /usr/local/bin/tab-apps apps 2>&1 | tail -3; cat /home/tab/.config/mimeapps.list /home/tab/.config/xfce4/helpers.rc
echo "@@ wrong key"; sed 's/^PLENTY_KEY_FPR=.*/PLENTY_KEY_FPR=0000/; s/installed zapfast; then/false; then/' /usr/local/bin/tab-apps > /tmp/bad; TAB_USER=tab ASSUME_YES=1 APPS=zapfast bash /tmp/bad apps 2>&1 | tail -2
echo "@@ repository that does not answer"; rm -f /etc/apt/sources.list.d/plenty.sources; sed 's#installed zapfast; then#false; then#; s#apt_i zapfast ||#false ||#; s#installed zapfast || rm#false || rm#' /usr/local/bin/tab-apps > /tmp/bad2; TAB_USER=tab ASSUME_YES=1 APPS=zapfast bash /tmp/bad2 apps 2>&1 | tail -2; ls /etc/apt/sources.list.d /etc/apt/keyrings
ls -la /home/tab/.config /home/tab/.local/share | head -30; mkdir -p /tmp/fo; tar -C /tmp/fo -xJf .github/revtest/fake-office.tar.xz; cp -r office /home/tab/office; chmod -R a+rX /tmp/fo; chown -R tab: /home/tab
sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
cat > /tmp/u.sh <<'U'
cd ~; export XDG_CURRENT_DESKTOP=XFCE DISPLAY=:9 XDG_RUNTIME_DIR=$HOME/run; mkdir -p -m 700 run Desktop f
(Xvfb :9 -screen 0 1280x800x24 >/dev/null 2>&1 &); sleep 2
cat > s.sh <<'S'
xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s Papirus; xfsettingsd 2>/dev/null & xfwm4 2>/dev/null & sleep 2
for e in doc docx xls xlsx ppt pptx docm ppsx; do echo x > f/a.$e; echo x > Desktop/a.$e; done
xfdesktop & xfce4-panel & sleep 4; thunar f & sleep 5     # already open when the icons arrive, as in a first installation
python3 - <<'P'
import sys; sys.path.insert(0,"/home/tab/office"); sys.dont_write_bytecode=True
import office365 as o
o.P="/tmp/fo"; o.ROOT=o.P+"/drive_c/Program Files/Microsoft Office/root"; o.file_icons()
P
sleep 12; import -window root live.png; thunar -q; pkill xfdesktop; sleep 2; xfdesktop & thunar f & sleep 6; import -window root icons.png; thunar -q; sleep 1
echo "@@ links"; for c in "xdg-open https://example.com/a" "gio open https://example.com/b" "exo-open https://example.com/c" "exo-open --launch WebBrowser https://example.com/d"; do $c >/dev/null 2>&1; sleep 4; pgrep -a -f "^/opt/google/chrome/chrome .*example.com" | grep -v -- "--type=" | cut -d" " -f2- | head -2; pkill -x chrome; sleep 2; done
mkdir -p .local/share/keyrings; printf '[keyring]\ndisplay-name=Default keyring\nctime=0\nmtime=0\nlock-on-idle=false\nlock-after=false\n' > .local/share/keyrings/Default_keyring.keyring; printf Default_keyring > .local/share/keyrings/default; chmod 600 .local/share/keyrings/*
zapfast > zf.log 2>&1 & sleep 20; import -window root zap.png; echo "@@ zapfast"; xdotool search --name "ZapFast" getwindowname; pgrep -a zapfast; head -c 1500 zf.log; zapfast quit; sleep 3; pgrep -a zapfast; gnome-keyring-daemon --replace --components=secrets >/dev/null 2>&1 & sleep 2
echo "@@ zapfast again, keyring read from the disk"; zapfast > zf2.log 2>&1 & sleep 12; grep -c "could not unlock" zf.log zf2.log; import -window root zap2.png; zapfast quit; sleep 2; grep -c '^\[[0-9]' .local/share/keyrings/Default_keyring.keyring
S
dbus-run-session -- bash s.sh 2>&1 | grep -v "Gtk-WARNING\|Gdk-\|dconf\|^$" | head -100
for f in live icons zap zap2; do convert $f.png -quality 80 $f.jpg; echo "@@@ $f"; base64 -w 3000 $f.jpg; echo "@@@ end"; done
U
chmod 755 /tmp/u.sh; sudo -u tab -H bash /tmp/u.sh
