#!/bin/bash
# Test only: Audacious' icon in the author's panel beside ZapFast and Claude, and the play/pause button
set -u; export DEBIAN_FRONTEND=noninteractive; rm -f /dev/fuse; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth x11-xserver-utils x11-utils x11-xkb-utils xkb-data xfonts-base fonts-dejavu-core adwaita-icon-theme xdg-utils libpulse0 pulseaudio-utils xvfb xdotool imagemagick sox binutils >/dev/null 2>&1
S=/usr/local/share/tab-chroot; mkdir -p $S; cp -r config/xfce $S/xfce; cp scripts/chroot/chrome-launch scripts/chroot/wine-soda scripts/chroot/thunar-hidden/thunar-hidden.{so,list} scripts/chroot/audacious-tray/audacious-tray.so $S/
TAB_USER=tab ASSUME_YES=1 APPS=docklike,papirus,claude,zapfast,audacious bash scripts/chroot/tab-apps apps 2>&1 | grep -E "WARN|ERROR|ready|failed"; TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -1; TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps integration 2>&1 | grep -E "WARN|ERROR|==>"
echo "@@ files"; cat /usr/local/bin/audacious /usr/local/bin/thunar; ls -l /usr/local/bin $S | grep -v xfce; for x in _Z19aud_drct_play_pausev _Z20aud_drct_get_playingv _Z19aud_drct_get_pausedv _Z14hook_associatePKcPFvPvS1_ES1_; do nm -D /usr/lib/aarch64-linux-gnu/libaudcore.so.5 | grep -c " T $x"; done; ldd /usr/bin/audacious | grep -E "gtk|Qt" ; grep -n Exec /usr/share/applications/audacious.desktop | head -3
mkdir -p /etc/pulse/client.conf.d /srv/pa; echo "default-server = 127.0.0.1" > /etc/pulse/client.conf.d/10-termux.conf
rm -f /var/cache/apt/archives/*.deb; apt-get -y -qq install --no-install-recommends --download-only pulseaudio >/dev/null 2>&1; for d in /var/cache/apt/archives/*.deb; do dpkg-deb -x "$d" /srv/pa; done; useradd -m term
cat > /tmp/fakeserver.sh <<'P'
L=/srv/pa/usr/lib/aarch64-linux-gnu; M=$(dirname $(find /srv/pa -name module-null-sink.so)); export HOME=/home/term XDG_RUNTIME_DIR=/home/term LD_LIBRARY_PATH=$L:$L/pulseaudio:$M
exec /srv/pa/usr/bin/pulseaudio -n --exit-idle-time=-1 --daemonize=no --dl-search-path=$M --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1" --load="module-null-sink sink_name=OpenSL_ES_sink"
P
chmod -R a+rX /srv/pa; (sudo -u term bash /tmp/fakeserver.sh > /tmp/pa.log 2>&1 &); sox -n -r 44100 -c 2 /tmp/tone.wav synth 300 sine 440 vol 0.5; chmod 644 /tmp/tone.wav
cat > /tmp/s.sh <<'T'
cd ~; export LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=XFCE PATH=/usr/local/bin:/usr/bin:/bin
bar() { sleep ${2:-2}; import -window root r.png; convert r.png -gravity southeast -crop 520x60+0+0 +repage -scale 200% bar-$1.png; }
stat() { echo "$1: audacious says $(audtool --playback-status 2>&1); button $(xdotool search --name 'Audacious play-pause' 2>/dev/null | wc -l)"; }
press() { w=$(xdotool search --name "$1" 2>/dev/null | tail -1); [ -n "$w" ] || { echo "no window $1"; return; }; eval $(xdotool getwindowgeometry --shell $w); xdotool mousemove $((X + WIDTH / 2)) $((Y + HEIGHT / 2)); sleep .5; xdotool click $2; echo "clicked $1 (${WIDTH}x$HEIGHT at $X,$Y) with button $2"; sleep 1.5; }
K=~/.local/share/keyrings; mkdir -p $K; printf '[keyring]\ndisplay-name=Default keyring\nctime=0\nmtime=0\nlock-on-idle=false\nlock-after=false\n' > $K/Default_keyring.keyring; printf Default_keyring > $K/default; chmod 700 $K; chmod 600 $K/*
audacious /tmp/tone.wav > a0.log 2>&1 & sleep 8; audtool --shutdown; sleep 3; ls ~/.config/audacious; F=~/.config/audacious/plugin-registry; head -12 $F; grep -n -A8 "statusicon" $F | head -24
grep -n "use_qt" ~/.config/audacious/config
echo "@@ status icon on, without the library"; python3 - <<'P'
import os,re
p=os.path.expanduser("~/.config/audacious/plugin-registry"); t=open(p).read().split("\n"); on=False
for i,l in enumerate(t):
    if re.match(r"(general|transport|playlist|input|effect|output|vis|iface) ",l): on="/statusicon.so" in l
    if on and l.startswith("enabled "): t[i]="enabled 1"; on=False
open(p,"w").write("\n".join(t))
P
(claude-desktop --no-sandbox >/dev/null 2>&1 &); (zapfast >/dev/null 2>&1 &); sleep 25
/usr/bin/audacious /tmp/tone.wav > a1.log 2>&1 & sleep 8; bar plain; echo "plain: $(grep -vE 'INFO|^$' a1.log | head -3)"; import -window root full.png; audtool --shutdown; sleep 3; echo "plain, at the end: $(grep -vE 'INFO|^$' a1.log | head -3)"
echo "@@ with the library"; audacious /tmp/tone.wav > a2.log 2>&1 & sleep 8; stat playing; bar playing; p=$(pgrep -n -x audacious); tr '\0' '\n' < /proc/$p/environ | grep -c PRELOAD; grep -c audacious-tray /proc/$p/maps
press 'Audacious play-pause' 1; stat "after one click"; bar paused; press 'Audacious play-pause' 1; stat "after another"; bar again
xwininfo -root -tree | grep -iE "audacious" | head
press '^audacious$' 2; stat "middle click on the icon of Audacious"; audtool --playback-stop; sleep 1; stat stopped; bar stopped; press 'Audacious play-pause' 1; stat "click when stopped"
audtool --plugin-enable statusicon off 2>/dev/null; sleep 2; stat "plugin off"; audtool --plugin-enable statusicon on 2>/dev/null; sleep 2; stat "plugin on again"; bar back
for i in $(seq 12); do audtool --playback-playpause; sleep .2; done; sleep 1; stat "12 fast changes"; audtool --shutdown; sleep 2; pgrep -x audacious | wc -l; grep -vE "INFO|^$" a2.log | head -8
T
cat > /tmp/u.sh <<'U'
cd ~; export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u) DISPLAY=:9 LANG=en_US.UTF-8 XDG_SESSION_TYPE=x11 GDK_BACKEND=x11; rm -rf "$XDG_RUNTIME_DIR"; mkdir -p -m 700 "$XDG_RUNTIME_DIR"; (Xvfb :9 -screen 0 1600x1000x24 >/dev/null 2>&1 &); sleep 2
timeout 280 dbus-run-session -- bash -c "startxfce4 >/dev/null 2>&1 & sleep 14; bash /tmp/s.sh" 2>&1 | grep -vE "dbus-daemon|WARNING|pw.conf|fuse|fallback|control socket|^$" | head -110
U
chmod 755 /tmp/*.sh; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix; sudo -u tab -H bash /tmp/u.sh
cd /home/tab; for f in bar-*.png full.png; do convert $f -quality 75 -resize '1100x>' /tmp/${f%.png}.jpg; echo "@@@ ${f%.png}"; base64 -w 3000 /tmp/${f%.png}.jpg; echo "@@@ end"; done
