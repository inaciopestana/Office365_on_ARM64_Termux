#!/bin/bash
# Test only: Audacious' default settings in a clean installation
set -u; export DEBIAN_FRONTEND=noninteractive; rm -f /dev/fuse; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth x11-xserver-utils x11-utils xkb-data xfonts-base fonts-dejavu-core adwaita-icon-theme xdg-utils libpulse0 pulseaudio-utils xvfb xdotool imagemagick sox wmctrl >/dev/null 2>&1
S=/usr/local/share/tab-chroot; mkdir -p $S/audacious; cp -r config/xfce $S/xfce; cp config/audacious/{config,plugin-registry} $S/audacious/; cp scripts/chroot/chrome-launch scripts/chroot/wine-soda scripts/chroot/thunar-hidden/thunar-hidden.{so,list} scripts/chroot/audacious-tray/audacious-tray.so $S/
TAB_USER=tab ASSUME_YES=1 APPS=docklike,papirus,audacious bash scripts/chroot/tab-apps apps 2>&1 | grep -E "WARN|ERROR|ready|failed"; TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -1; TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps integration 2>&1 | grep -E "WARN|ERROR|==>"
echo "@@ files"; ls -la /home/tab/.config/audacious; ls -ld /home/tab/.config; cp .github/revtest/aud-enabled.txt /tmp/; chmod 644 /tmp/aud-enabled.txt
sox -n -r 44100 -c 2 /tmp/tone.wav synth 300 sine 440 vol 0.5; cp /tmp/tone.wav /tmp/tone2.wav; chmod 644 /tmp/*.wav
cat > /tmp/s.sh <<'T'
cd ~; export LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=XFCE PATH=/usr/local/bin:/usr/bin:/bin
audacious > a.log 2>&1 & sleep 8; import -window root first.png; echo "first opening: windows $(xdotool search --onlyvisible --name ' - Audacious$|^Audacious$' | wc -l), button $(xdotool search --name 'Audacious play-pause' | wc -l)"
audacious /tmp/tone.wav; sleep 3; audacious /tmp/tone2.wav; sleep 3; echo "songs in the playlist after opening two files: $(audtool --playlist-length); $(audtool --playback-status)"
wmctrl -l; wmctrl -c ' - Audacious'; sleep 3; echo "after closing the window: visible $(wmctrl -l | grep -c Audacious), running $(pgrep -x audacious | wc -l), $(audtool --playback-status)"; import -window root closed.png
echo "clicking the icon: "; w=$(xdotool search --name '^audacious$' | tail -1); eval $(xdotool getwindowgeometry --shell $w); xdotool mousemove $((X+20)) $((Y+20)) click 1; sleep 2; echo "visible $(wmctrl -l | grep -c Audacious)"
audtool --shutdown; sleep 3
python3 - > now.txt <<'P'
import os,re
cur=None; out=[]
for l in open(os.path.expanduser("~/.config/audacious/plugin-registry")):
    m=re.match(r"(transport|playlist|input|effect|output|vis|general|iface) (/.*)",l.rstrip("\n"))
    if m: cur=m[1]+" "+m[2].split("/")[-1]
    elif cur and l.startswith("enabled "): out.append(cur+" "+l[8:].strip())
print("\n".join(sorted(out)))
P
echo "plugins different from the author's:"; diff /tmp/aud-enabled.txt now.txt && echo none; echo "-- config"; grep -v column ~/.config/audacious/config
T
cat > /tmp/u.sh <<'U'
cd ~; export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u) DISPLAY=:9 LANG=en_US.UTF-8 XDG_SESSION_TYPE=x11 GDK_BACKEND=x11; rm -rf "$XDG_RUNTIME_DIR"; mkdir -p -m 700 "$XDG_RUNTIME_DIR"; (Xvfb :9 -screen 0 1600x1000x24 >/dev/null 2>&1 &); sleep 2
timeout 200 dbus-run-session -- bash -c "startxfce4 >/dev/null 2>&1 & sleep 14; bash /tmp/s.sh" 2>&1 | grep -vE "dbus-daemon|WARNING|fuse|control socket|^$|pw.conf" | head -90
U
chmod 755 /tmp/*.sh; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix; sudo -u tab -H bash /tmp/u.sh
echo "@@ a second time, with settings of the person"; echo "mine" > /home/tab/.config/audacious/config; TAB_USER=tab ASSUME_YES=1 APPS=audacious bash scripts/chroot/tab-apps apps >/dev/null 2>&1; cat /home/tab/.config/audacious/config
cd /home/tab; for f in first.png closed.png; do convert $f -quality 75 -resize 900x /tmp/${f%.png}.jpg; echo "@@@ ${f%.png}"; base64 -w 3000 /tmp/${f%.png}.jpg; echo "@@@ end"; done
