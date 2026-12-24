#!/bin/bash
# Test only: OneDrive as a folder on Ubuntu 26.04 arm64, with the sudo bridge of ubuntu-chroot.sh and a stand-in for Microsoft's servers
set -u; export DEBIAN_FRONTEND=noninteractive; W=$PWD
apt-get install -y -qq --no-install-recommends xvfb dbus-x11 xfce4-settings xfwm4 xfconf thunar gvfs tumbler papirus-icon-theme adwaita-icon-theme librsvg2-common imagemagick xdotool x11-utils fonts-dejavu-core procps bubblewrap at-spi2-core python3 fuse3 openssl libglib2.0-bin util-linux >/dev/null 2>&1
sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
curl -fsSL -o /tmp/rclone.deb https://github.com/rclone/rclone/releases/download/v1.76.1/rclone-v1.76.1-linux-arm64.deb; echo "9265560cfed1f2aad3f1db645cc807df1d635e7d0db276343f1f5d3dd94b9163  /tmp/rclone.deb" | sha256sum -c && dpkg -i /tmp/rclone.deb | tail -1
install -m 755 .github/revtest/onedrive-folder /usr/local/bin/
# the real bridge: the setuid programs do not work, like on the tablet
chmod u-s /usr/bin/fusermount3 /usr/bin/sudo* /usr/lib/cargo/bin/sudo 2>/dev/null; rm -f /dev/fuse; grep -c fuse /proc/filesystems
python3 - <<'P'
s=open("scripts/ubuntu-chroot.sh").read(); a=s.index("write_bridge_files() {"); b=s.index("# ---- performance",a)
open("/tmp/bridge.sh","w").write('R=; BR=/run/rootbridge; BB=; info() { echo "$@"; }; enter() { shift; "$@"; }\n'+s[a:b]+'\nwrite_bridge_files; install_bridge_sudo; start_bridge "$1"; cat /run/bridge.pid\n')
P
bash /tmp/bridge.sh "$(id -u tab)"
echo "127.0.0.1 graph.microsoft.com login.microsoftonline.com" >> /etc/hosts; (cd /tmp; openssl req -x509 -newkey rsa:2048 -nodes -keyout ca.key -out ca.pem -days 3 -subj "/CN=test only" -addext "keyUsage=critical,keyCertSign,cRLSign"
openssl req -newkey rsa:2048 -nodes -keyout s.key -out s.csr -subj "/CN=graph.microsoft.com"; printf 'subjectAltName=DNS:graph.microsoft.com,DNS:login.microsoftonline.com' > ext; openssl x509 -req -in s.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3 -extfile ext -out s.pem) 2>/dev/null; chmod a+r /tmp/ca.pem
python3 .github/revtest/od/graph.py /tmp/s.pem /tmp/s.key 8099 >/tmp/graph.log 2>&1 & sleep 1
for f in "Dados/relatorio ç ã.docx" "Dados/planilha.xlsx" "Aulas/aula 7.pptx" "Fotos/foto.jpg" "leia.txt"; do echo "conteudo de $f" | curl -s -X POST --data-binary @- "localhost:8099/put?path=/$(python3 -c 'import sys,urllib.parse as u; print(u.quote(sys.argv[1]))' "$f")" >/dev/null; done
convert -size 1200x900 plasma: /tmp/f.jpg; curl -s -X POST --data-binary @/tmp/f.jpg "localhost:8099/put?path=/Fotos/foto.jpg"; echo
cat > /tmp/u.sh <<'U'
cd ~; export RCLONE_CA_CERT=/tmp/ca.pem SSL_CERT_FILE=/tmp/ca.pem XDG_CURRENT_DESKTOP=XFCE DISPLAY=:9 XDG_RUNTIME_DIR=$HOME/run ONEDRIVE_POLL=3 ONEDRIVE_CHECK=5; mkdir -p -m 700 run; mkdir -p .local/bin
printf '#!/bin/sh\ncurl -sL --cacert /tmp/ca.pem -o /dev/null "$1" &\n' > .local/bin/chrome-launch; chmod +x .local/bin/chrome-launch
(Xvfb :9 -screen 0 1100x700x24 >/dev/null 2>&1 &); sleep 2
cat > s.sh <<'S'
xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s Papirus; xfsettingsd & sleep 1; xfwm4 & sleep 2
echo "@@ sudo bridge"; sudo id -u
echo "@@ setup"; onedrive-folder setup; ls -l /dev/fuse; findmnt ~/OneDrive; cat /run/mount/utab; ls -R ~/OneDrive; ps -o user,comm -C rclone
curl -s -X POST localhost:8099/reqs > /dev/null
xfconf-query -c thunar -p /misc-thumbnail-mode -n -t string -s THUNAR_THUMBNAIL_MODE_ALWAYS
thunar ~/OneDrive/Fotos & sleep 8; import -window root a.png; echo "@@ downloads caused by looking at a folder of pictures with thumbnails on:"; curl -s -X POST localhost:8099/reqs | grep content; grep -n Excludes ~/.config/tumbler/tumbler.rc | sort | uniq -c | head -3
thunar -q; sleep 1; thunar ~/OneDrive & sleep 6; import -window root b.png
echo "@@ changes with the window open"; curl -s -X POST localhost:8099/reqs >/dev/null; ls -lR ~/OneDrive >/dev/null; curl -s -X POST localhost:8099/reqs | grep -v /delta
curl -s -X POST --data-binary novo "localhost:8099/put?path=/chegou-agora.txt"; curl -s -X POST "localhost:8099/del?path=/leia.txt"; curl -s -X POST "localhost:8099/mv?path=/Aulas&to=/Aulas-2027"; sleep 7; import -window root d.png; ls ~/OneDrive
curl -s -X POST --data-binary "conteudo de leia.txt" "localhost:8099/put?path=/leia.txt"; sleep 6
echo "@@ delete"; xdotool search --name "OneDrive" windowactivate; sleep 1; xdotool mousemove 244 240 click 1; sleep 1; xdotool key Delete; sleep 3; import -window root c.png
gio trash ~/OneDrive/leia.txt; xdotool key Escape; sleep 1
echo "@@ url"; onedrive-folder url ~/OneDrive/Dados/relat*.docx
echo "@@ status"; cat ~/OneDrive/leia.txt; onedrive-folder status; ls -la ~ | grep OneDrive; cat ~/.config/gtk-3.0/bookmarks
thunar -q; echo "@@ log out: programs get TERM, as in ubuntu-chroot.sh"; pkill -TERM -u tab -x python3; pkill -TERM -u tab -x rclone; sleep 5; grep OneDrive /proc/self/mounts; ps -u tab -o comm= | sort | uniq -c
echo "@@ again"; onedrive-folder start; tail -4 ~/.cache/onedrive-folder/rclone.log; ls ~/OneDrive; onedrive-folder stop; stat -c '%a %n' ~/OneDrive; touch ~/OneDrive/x
S
dbus-run-session -- bash s.sh 2>&1 | grep -v "dbind\|dbus-daemon\|WARNING\|^$" | head -120
for f in a b c d; do convert $f.png -quality 80 $f.jpg; echo "@@@ $f"; base64 -w 3000 $f.jpg; echo "@@@ end"; done
U
chmod 755 /tmp/u.sh; su tab -c "bash /tmp/u.sh"; tail -5 /run/rootbridge/log
