#!/bin/bash
# Test only: the item 'onedrive' of tab-apps on Ubuntu 26.04 arm64: bookmark, launcher inside the folder, sign-in with a double click
set -u; export DEBIAN_FRONTEND=noninteractive; W=$PWD
apt-get install -y -qq --no-install-recommends xvfb dbus-x11 xfce4-settings xfwm4 xfconf thunar gvfs tumbler papirus-icon-theme adwaita-icon-theme librsvg2-common imagemagick xdotool x11-utils fonts-dejavu-core procps bubblewrap at-spi2-core openssl libglib2.0-bin xfce4-terminal language-pack-pt >/dev/null 2>&1
sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
mkdir -p /usr/local/share/tab-chroot; install -m 755 .github/revtest/onedrive-folder /usr/local/share/tab-chroot/; install -m 755 .github/revtest/tab-apps /usr/local/bin/tab-apps
export TAB_USER=tab ASSUME_YES=1 KB=br
APPS=onedrive bash /usr/local/bin/tab-apps apps 2>&1 | tail -12; echo "rc $?"; dpkg-query -W rclone; echo "@@ twice"; APPS=onedrive bash /usr/local/bin/tab-apps apps 2>&1 | tail -4
find /home/tab -not -user tab; ls -la /home/tab /home/tab/OneDrive/; cat /home/tab/.config/gtk-3.0/bookmarks /home/tab/.config/mimeapps.list
chmod u-s /usr/bin/fusermount3 /usr/bin/sudo* /usr/lib/cargo/bin/sudo 2>/dev/null; rm -f /dev/fuse
python3 - <<'P'
s=open("scripts/ubuntu-chroot.sh").read(); a=s.index("write_bridge_files() {"); b=s.index("# ---- performance",a)
open("/tmp/bridge.sh","w").write('R=; BR=/run/rootbridge; BB=; info() { echo "$@"; }; enter() { shift; "$@"; }\n'+s[a:b]+'\nwrite_bridge_files; install_bridge_sudo; start_bridge "$1"; cat /run/bridge.pid\n')
P
bash /tmp/bridge.sh "$(id -u tab)"
echo "127.0.0.1 graph.microsoft.com login.microsoftonline.com" >> /etc/hosts; (cd /tmp; openssl req -x509 -newkey rsa:2048 -nodes -keyout ca.key -out ca.pem -days 3 -subj "/CN=test only" -addext "keyUsage=critical,keyCertSign,cRLSign"
openssl req -newkey rsa:2048 -nodes -keyout s.key -out s.csr -subj "/CN=graph.microsoft.com"; printf 'subjectAltName=DNS:graph.microsoft.com,DNS:login.microsoftonline.com' > ext; openssl x509 -req -in s.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3 -extfile ext -out s.pem) 2>/dev/null; chmod a+r /tmp/ca.pem
python3 .github/revtest/od/graph.py /tmp/s.pem /tmp/s.key 8099 >/tmp/graph.log 2>&1 & sleep 1
for f in Dados/relatorio.docx Aulas/aula.pptx leia.txt; do echo "conteudo de $f" | curl -s -X POST --data-binary @- "localhost:8099/put?path=/$f" >/dev/null; done
cat > /tmp/u.sh <<'U'
cd ~; export RCLONE_CA_CERT=/tmp/ca.pem SSL_CERT_FILE=/tmp/ca.pem XDG_CURRENT_DESKTOP=XFCE DISPLAY=:9 XDG_RUNTIME_DIR=$HOME/run ONEDRIVE_POLL=3 LANG=pt_BR.UTF-8 LC_ALL=pt_BR.UTF-8; mkdir -p -m 700 run; mkdir -p .local/bin
printf '#!/bin/sh\ncurl -sL --cacert /tmp/ca.pem -o /dev/null "$1" &\n' > .local/bin/chrome-launch; chmod +x .local/bin/chrome-launch
(Xvfb :9 -screen 0 1100x700x24 >/dev/null 2>&1 &); sleep 2
cat > s.sh <<'S'
xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s Papirus; xfsettingsd & sleep 1; xfwm4 & sleep 2
thunar ~ & sleep 6; import -window root a.png; xdotool mousemove 80 214 click 1; sleep 3; import -window root b.png
xdotool mousemove 244 140 click --repeat 2 --delay 120 1; sleep 3; import -window root c.png; echo '@@ from the file:'; ps -u tab -o args | grep onedrive | cut -c1-150; sleep 12; import -window root d.png
xdotool search --name . getwindowname %@ 2>/dev/null | sort | uniq -c | head; onedrive-folder status
S
dbus-run-session -- bash s.sh 2>&1 | grep -v "dbind\|dbus-daemon\|WARNING\|^$" | head -60
for f in a b c d; do convert $f.png -quality 80 $f.jpg; echo "@@@ $f"; base64 -w 3000 $f.jpg; echo "@@@ end"; done
U
chmod 755 /tmp/u.sh; su tab -c "bash /tmp/u.sh"
