#!/bin/bash
# Test only: sound of ZapFast's own library and of Audacious before and after; Thunar's hidden files; theme of Qt programs
set -u; export DEBIAN_FRONTEND=noninteractive; rm -f /dev/fuse; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null; W=$PWD
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth x11-xserver-utils x11-utils x11-xkb-utils xkb-data xfonts-base fonts-dejavu-core adwaita-icon-theme xdg-utils libpulse0 pulseaudio-utils xvfb xdotool imagemagick sox >/dev/null 2>&1
mkdir -p /usr/local/share/tab-chroot; cp -r config/xfce /usr/local/share/tab-chroot/xfce; cp scripts/chroot/chrome-launch scripts/chroot/thunar-hidden/thunar-hidden.so scripts/chroot/thunar-hidden/thunar-hidden.list /usr/local/share/tab-chroot/
TAB_USER=tab ASSUME_YES=1 APPS=thunar,zapfast bash scripts/chroot/tab-apps apps 2>&1 | grep -E "WARN|ERROR|ready"; TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -1
mkdir -p /etc/pulse/client.conf.d; echo "default-server = 127.0.0.1" > /etc/pulse/client.conf.d/10-termux.conf
echo "@@ sound: what is there before"; dpkg-query -W -f='${Package} ${Status}\n' libasound2-plugins pipewire 2>/dev/null; ls /etc/asound.conf /etc/alsa/conf.d 2>&1 | head
# a PulseAudio like Termux's, unpacked in a folder of its own, so that its packages do not change this system
mkdir -p /srv/pa; rm -f /var/cache/apt/archives/*.deb; apt-get -y -qq install --no-install-recommends --download-only pulseaudio >/dev/null 2>&1; for d in /var/cache/apt/archives/*.deb; do dpkg-deb -x "$d" /srv/pa; done; ls /srv/pa/usr/bin | grep -x pulseaudio; useradd -m term
cat > /tmp/fakeserver.sh <<'P'
L=/srv/pa/usr/lib/aarch64-linux-gnu; export HOME=/home/term XDG_RUNTIME_DIR=/home/term LD_LIBRARY_PATH=$L:$L/pulseaudio
exec /srv/pa/usr/bin/pulseaudio -n --exit-idle-time=-1 --daemonize=no --dl-search-path=$(dirname $(find /srv/pa -name module-null-sink.so)) --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1" --load="module-null-sink sink_name=OpenSL_ES_sink"
P
chmod -R a+rX /srv/pa; (sudo -u term bash /tmp/fakeserver.sh > /tmp/pa.log 2>&1 &); for i in $(seq 20); do sudo -u tab pactl info >/dev/null 2>&1 && break; sleep 1; done
sudo -u tab -H pactl info 2>&1 | grep -E "Server (String|Name)|Default Sink|refused"; tail -2 /tmp/pa.log; dpkg -s libasound2-plugins 2>/dev/null | grep Status
echo "@@ ZapFast's sound library (fastframe-audio 0.20.0), built from its source"
apt-get -y -qq install --no-install-recommends curl ca-certificates gcc clang libclang-dev libpipewire-0.3-dev libasound2-dev pkg-config git   >/dev/null 2>&1; export CARGO_HOME=/tmp/cargo RUSTUP_HOME=/tmp/rustup; curl -fsSL https://sh.rustup.rs | sh -s -- -y -q --profile minimal --no-modify-path >/dev/null 2>&1; export PATH=/tmp/cargo/bin:$PATH; rustc --version
git clone -q --depth 1 --branch v0.20.0 https://github.com/crmne/fastframe /tmp/ff 2>/dev/null; cd /tmp/ff; (cargo build -q -p fastframe-audio --example idle --example devices 2>&1 | tail -5); ls -la target/debug/examples/idle; cd $W; chmod -R a+rX /tmp/ff; dpkg -s libasound2-plugins 2>/dev/null | grep Status
sox -n -r 44100 -c 2 /tmp/tone.wav synth 40 sine 440 vol 0.5; chmod 644 /tmp/tone.wav
apt-get -y -qq install audacious >/dev/null 2>&1; dpkg-query -W -f='${Package} ${Status}\n' libasound2-plugins pipewire qt6-gtk-platformtheme 2>/dev/null
cat > /tmp/s.sh <<'S'
cd ~; export LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=XFCE PATH=/usr/local/bin:/usr/bin:/bin
heard() { timeout 5 parec -s 127.0.0.1 -d OpenSL_ES_sink.monitor --format=s16le --rate=44100 --channels=2 > ~/h.raw 2>/dev/null; python3 -c "
import array,os;a=array.array('h');d=open(os.path.expanduser('~/h.raw'),'rb').read();a.frombytes(d[:len(d)//2*2]);print('   loudest sample heard at Android:',max(map(abs,a)) if a else 'nothing')"; }
clients() { pactl list sink-inputs 2>/dev/null | grep -E "application.name =|Sample Spec" | tr -s '\t ' ' ' | tr '\n' ';'; echo; }
echo "[$1] ZapFast's library:"; (timeout 12 /tmp/ff/target/debug/examples/idle 2>&1 | head -4 | sed 's/^/   /' &) ; sleep 4; heard; clients; sleep 5
echo "[$1] Audacious:"; audacious -V /tmp/tone.wav > aud.log 2>&1 & sleep 7; heard; clients; grep -E "Trying to start|Starting selected|ERROR|WARN|failed" aud.log | cut -c1-170 | sed 's/^/   /' | uniq -c | head -8; w=$(xdotool search --onlyvisible --name Audacious | tail -1); import -window root aud-$1.png; pkill audacious; sleep 1
echo "[$1] aplay-like (paplay is always direct):"; which aplay
if [ "$1" = after ]; then
  mkdir -p "Músicas/All New"; cd "Músicas/All New"; for f in "AlbumArt_{1A3C3418-D4B7-4FB9-9328-CD5FEE84F96A}_Small.jpg" "AlbumArt_{1A3C3418-D4B7-4FB9-9328-CD5FEE84F96A}_Large.jpg" AlbumArtSmall.jpg Folder.jpg Thumbs.db desktop.ini "AlbumArt minha foto.jpg" "folder photo.jpg" song.mp3 "outra música.mp3" .dotfile; do : > "$f"; done; cd ~
  thunar "Músicas/All New" & sleep 7; w=$(xdotool search --onlyvisible --class thunar | tail -1); import -window $w th1.png; xdotool windowactivate $w key ctrl+h; sleep 3; import -window $w th2.png; xdotool key ctrl+h; sleep 1; p=$(pgrep -n -x -i thunar); echo "thunar: $(tr '\0' ' ' < /proc/$p/cmdline) library loaded: $(grep -c thunar-hidden /proc/$p/maps)"; thunar -q; sleep 2
  gdbus call --session --dest org.freedesktop.FileManager1 --object-path /org/freedesktop/FileManager1 --method org.freedesktop.FileManager1.ShowFolders "['file:///home/tab/M%C3%BAsicas/All%20New']" ""; sleep 5; p=$(pgrep -n -x -i thunar); echo "opened by another program: $(tr '\0' ' ' < /proc/$p/cmdline) library: $(grep -c thunar-hidden /proc/$p/maps)"
  w=$(xdotool search --onlyvisible --class thunar | tail -1); import -window $w th3.png; thunar -q
  mkdir -p ~/.config/tab-chroot; : > ~/.config/tab-chroot/thunar-hidden.list; thunar "Músicas/All New" & sleep 6; w=$(xdotool search --onlyvisible --class thunar | tail -1); import -window $w th4.png; thunar -q; sleep 1; { echo '!.*'; cat /usr/local/share/tab-chroot/thunar-hidden.list; } > ~/.config/tab-chroot/thunar-hidden.list; thunar "Músicas/All New" & sleep 6; w=$(xdotool search --onlyvisible --class thunar | tail -1); import -window $w th5.png; thunar -q; rm ~/.config/tab-chroot/thunar-hidden.list
  for x in "kcalc|kcalc" "keepassxc|keepassxc"; do IFS='|' read c k <<< "$x"; $c >/dev/null 2>&1 & p=$!; sleep 9; import -window root "app-$k.png"; kill $p; sleep 1; done
fi
S
cat > /tmp/u.sh <<'U'
cd ~; export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u) DISPLAY=:9 LANG=en_US.UTF-8 XDG_SESSION_TYPE=x11 GDK_BACKEND=x11; rm -rf "$XDG_RUNTIME_DIR"; mkdir -p -m 700 "$XDG_RUNTIME_DIR"; (Xvfb :9 -screen 0 1400x900x24 >/dev/null 2>&1 &); sleep 2
timeout 240 dbus-run-session -- bash -c "command -v gsettings >/dev/null && gsettings set org.gnome.desktop.interface color-scheme prefer-dark; startxfce4 >/dev/null 2>&1 & sleep 14; bash /tmp/s.sh $1" 2>&1 | grep -vE "dbus-daemon|WARNING|pw.conf|fuse|fallback|control socket|^$" | head -80
U
chmod 755 /tmp/*.sh; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix
run() { echo "@@ $1"; sudo -u tab -H bash /tmp/u.sh $1; pkill -u tab; sleep 2; pkill -9 -u tab; rm -f /tmp/.X9-lock; }
grep last-show-hidden /home/tab/.config/xfce4/xfconf/xfce-perchannel-xml/thunar.xml; sed -i "s/\(last-show-hidden.*value=.\)false/\1true/" /home/tab/.config/xfce4/xfconf/xfce-perchannel-xml/thunar.xml
run before
echo "@@ integration"; TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps integration 2>&1 | grep -vE "^(Get|Hit|Selecting|Preparing|Unpacking|Reading|Building)" | tail -8; cat /etc/asound.conf /usr/local/bin/thunar; ls -l /usr/local/bin /usr/local/share/dbus-1/services; dpkg-divert --list "*pipewire.so"; cat /usr/local/share/dbus-1/services/org.xfce.Thunar.service
apt-get -y -qq install kcalc keepassxc >/dev/null 2>&1; dpkg-query -W -f='${Package} ${Status}\n' qt6-gtk-platformtheme qt5-gtk-platformtheme 2>/dev/null
grep last-show-hidden /home/tab/.config/xfce4/xfconf/xfce-perchannel-xml/thunar.xml
run after
echo "@@ a second time, and with audacious installed again"; TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps integration 2>&1 | tail -1; apt-get -y -qq install --reinstall audacious-plugins >/dev/null 2>&1; ls /usr/lib/aarch64-linux-gnu/audacious/Output/ /usr/local/lib/tab-chroot
cd /home/tab; for f in aud-*.png th?.png app-*.png; do convert $f -resize 45% -quality 65 /tmp/${f%.png}.jpg; echo "@@@ ${f%.png}"; base64 -w 3000 /tmp/${f%.png}.jpg; echo "@@@ end"; done
