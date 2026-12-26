#!/bin/bash
# Test only: a song opened from the file manager starts Audacious in the tray, without its window
set -u; export DEBIAN_FRONTEND=noninteractive; rm -f /dev/fuse; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal thunar shared-mime-info gvfs libglib2.0-bin dbus-x11 xauth x11-xserver-utils x11-utils xkb-data xfonts-base fonts-dejavu-core adwaita-icon-theme xdg-utils libpulse0 pulseaudio pulseaudio-utils xvfb xdotool imagemagick sox wmctrl >/dev/null 2>&1
S=/usr/local/share/tab-chroot; mkdir -p $S/audacious; cp -r config/xfce $S/xfce; cp config/audacious/{config,plugin-registry} $S/audacious/; cp scripts/chroot/chrome-launch scripts/chroot/wine-soda scripts/chroot/thunar-hidden/thunar-hidden.{so,list} scripts/chroot/audacious-tray/audacious-tray.so $S/
TAB_USER=tab ASSUME_YES=1 APPS=docklike,papirus,audacious bash scripts/chroot/tab-apps apps 2>&1 | grep -E "WARN|ERROR|ready|failed"; TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -1; TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps integration 2>&1 | grep -E "WARN|ERROR|==>"
echo "@@ files"; mkdir -p /tmp/music; for n in 1 2 3; do sox -n -r 44100 -c 2 /tmp/music/$n.wav synth 300 sine ${n}40 vol 0.3; done; chown -R tab /tmp/music
cat > /tmp/s.sh <<'T'
cd ~; export LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=XFCE PATH=/usr/local/bin:/usr/bin:/bin
pulseaudio --start --exit-idle-time=-1 -n -L "module-native-protocol-unix" -L "module-null-sink" >/dev/null 2>&1; pactl info 2>/dev/null | grep "Default Sink"
xprop -root -spy _NET_CLIENT_LIST 2>/dev/null | while read -r l; do for w in $(echo "$l" | grep -o "0x[0-9a-f]*"); do n=$(xprop -id $w WM_CLASS 2>/dev/null | sed 's/.*= //'); echo "$w $n" >> windows.log; done; done >/dev/null 2>&1 &
seen() { grep -ci audacious windows.log 2>/dev/null; }
alive() { ps -C audacious -o stat= | grep -vc Z; }
reset() { : > windows.log; }
state() { echo "$1: window on screen $(wmctrl -lx | grep -ci audacious), any Audacious window ever shown in this step $(sort -u windows.log | grep -ci audacious), running $(alive), $(audtool --playback-status 2>&1 | head -1), $(audtool --playlist-length 2>/dev/null) song(s), tray $(xdotool search --name 'Audacious play-pause' 2>/dev/null | wc -l)"; }
stop() { audtool --shutdown; for i in $(seq 20); do [ $(alive) = 0 ] && break; sleep .5; done; reset; }
pick() { wmctrl -a music; sleep 1; xdotool key --clearmodifiers Escape; xdotool type "$1.wav"; sleep 1; xdotool key Return Return; }
gio mime audio/x-wav | head -1; reset
thunar /tmp/music >/dev/null 2>&1 & sleep 6; import -window root thunar.png
eval $(xdotool getwindowgeometry --shell $(xdotool search --onlyvisible --name music | tail -1)); echo "Thunar $X $Y $WIDTH $HEIGHT"
echo "-- 1. first song, opened in Thunar"; xdotool key Right; sleep 1; xdotool key Return; sleep 9; state "first song"; import -window root song.png
echo "-- 2. another song, Audacious already in the tray"; reset; gio open /tmp/music/2.wav; sleep 5; state "second song"
echo "-- 3. click on the icon"; w=$(xdotool search --name '^audacious$' | tail -1); eval $(xdotool getwindowgeometry --shell $w); xdotool mousemove $((X+20)) $((Y+20)) click 1; sleep 2; state "clicked"; import -window root clicked.png
echo "-- 4. a song with the window open"; gio open /tmp/music/3.wav; sleep 4; state "third song"
echo "-- 5. quit with the window open, then a song"; stop; gio open /tmp/music/1.wav; sleep 9; state "song"
echo "-- 6. quit in the tray, then from the menu"; stop; gio launch /usr/share/applications/audacious.desktop; sleep 7; state "menu"
echo "-- 7. close the window, open from the menu while it is running"; wmctrl -x -c audacious; sleep 2; state "closed"; gio launch /usr/share/applications/audacious.desktop; sleep 3; state "menu again"
echo "-- 8. 'Close to the system tray' off"; stop; sed -i 's/^close_to_tray=TRUE/close_to_tray=FALSE/' .config/audacious/config; grep -c close_to_tray=TRUE .config/audacious/config; gio open /tmp/music/1.wav; sleep 7; state "song"; stop; printf '\n[statusicon]\nclose_to_tray=TRUE\ndisable_popup=TRUE\n' >> .config/audacious/config
echo "-- 9. no tray in the panel"; xfce4-panel -q; sleep 3; gio open /tmp/music/1.wav; sleep 3; state "after 3 s"; sleep 5; state "after 8 s"; stop; (xfce4-panel >/dev/null 2>&1 &); sleep 5
echo "-- 10. plugin off"; python3 - <<'P'
import os,re
p=os.path.expanduser("~/.config/audacious/plugin-registry"); s=open(p).read(); i=s.index("/statusicon.so"); j=s.index("enabled 1",i); open(p,"w").write(s[:j]+"enabled 0"+s[j+9:])
P
gio open /tmp/music/1.wav; sleep 7; state "song"; stop
echo "-- 11. from the menu with the last state hidden, and an option alone"; printf '\n[audacious]\nshow_interface=FALSE\n' >> .config/audacious/config; audacious --play-pause >/dev/null 2>&1 & sleep 6; state "option only"; stop; echo "-- config"; grep -v column .config/audacious/config; coredumpctl 2>/dev/null | tail -2; pkill -x thunar; echo finished
T
cat > /tmp/u.sh <<'U'
cd ~; export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u) DISPLAY=:9 LANG=en_US.UTF-8 XDG_SESSION_TYPE=x11 GDK_BACKEND=x11; rm -rf "$XDG_RUNTIME_DIR"; mkdir -p -m 700 "$XDG_RUNTIME_DIR"; (Xvfb :9 -screen 0 1600x1000x24 >/dev/null 2>&1 &); sleep 2
timeout 300 dbus-run-session -- bash -c "startxfce4 >/dev/null 2>&1 & sleep 14; bash /tmp/s.sh" > /tmp/out.txt 2>&1; pkill -u tab xprop; grep --line-buffered -vE "dbus-daemon|WARNING|fuse|control socket|^$|pw.conf" /tmp/out.txt | head -90
U
chmod 755 /tmp/*.sh; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix; timeout 400 sudo -u tab -H bash /tmp/u.sh > /tmp/all.txt 2>&1 < /dev/null; cat /tmp/all.txt
cd /home/tab; for f in thunar.png song.png clicked.png; do convert $f -quality 75 -resize 900x /tmp/${f%.png}.jpg; echo "@@@ ${f%.png}"; base64 -w 3000 /tmp/${f%.png}.jpg; echo "@@@ end"; done
