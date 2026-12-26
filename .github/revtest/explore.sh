#!/bin/bash
# Test only: how the programs open the sound and the theme, before changing anything
set -u; export DEBIAN_FRONTEND=noninteractive; rm -f /dev/fuse; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth x11-xserver-utils x11-utils x11-xkb-utils xkb-data xfonts-base fonts-dejavu-core adwaita-icon-theme xdg-utils libpulse0 pulseaudio-utils xvfb xdotool imagemagick binutils file >/dev/null 2>&1
mkdir -p /usr/local/share/tab-chroot; cp -r config/xfce /usr/local/share/tab-chroot/xfce; cp scripts/chroot/chrome-launch /usr/local/share/tab-chroot/
TAB_USER=tab ASSUME_YES=1 APPS=thunar,mousepad,chrome,claude,zapfast bash scripts/chroot/tab-apps apps 2>&1 | grep -E "WARN|ERROR|ready"
TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -1
bash office/dependencies.sh pt-BR 2>&1 | tail -1
mkdir -p /etc/pulse/client.conf.d; echo "default-server = 127.0.0.1" > /etc/pulse/client.conf.d/10-termux.conf
echo "@@ sound: what zapfast uses"; Z=$(readlink -f $(command -v zapfast)); file $Z | cut -c1-120; ldd $Z | grep -iE "asound|pulse|pipewire|jack"; strings -n 6 $Z | grep -iE "cpal|libpulse|pulseaudio|pipewire|rodio|requested audio device|No sound output" | cut -c1-160 | sort | uniq | head -20
dpkg-query -W -f='${Package} ${Version}\n' 'libasound2*' 'alsa*' 'pipewire*' 'libpipewire*' 'libspa*' 'pulseaudio*' zapfast 2>/dev/null; ls /etc/alsa/conf.d /usr/share/alsa/alsa.conf.d /etc/asound.conf 2>&1
echo "@@ sound: a server like the one of Termux"
apt-get -y -qq install --no-install-recommends pulseaudio alsa-utils sox >/dev/null 2>&1; useradd -m term
cat > /tmp/pa.sh <<'P'
export XDG_RUNTIME_DIR=/tmp/pa-term HOME=/home/term; mkdir -p -m 700 $XDG_RUNTIME_DIR
exec pulseaudio -n --exit-idle-time=-1 --daemonize=no --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1" --load="module-null-sink sink_name=OpenSL_ES_sink"
P
chmod 755 /tmp/pa.sh; (sudo -u term bash /tmp/pa.sh >/tmp/pa.log 2>&1 &); sleep 3; apt-get -y -qq install --no-install-recommends audacious 2>&1 | grep -E "^Setting up (audac|libpipe|pipew|libasound)"; 
sudo -u tab -H pactl info | grep -E "Server (String|Name)|Default Sink"
heard() { sudo -u tab -H timeout 6 parec -s 127.0.0.1 -d OpenSL_ES_sink.monitor --format=s16le --rate=44100 --channels=2 > /tmp/h.raw 2>/dev/null; python3 -c "
import array;a=array.array('h');d=open('/tmp/h.raw','rb').read();a.frombytes(d[:len(d)//2*2]);print('   heard:',max(map(abs,a)) if a else 'nothing')"; }
sox -n -r 44100 -c 2 /tmp/tone.wav synth 20 sine 440 vol 0.5; chmod 644 /tmp/tone.wav
echo "-- paplay"; (sudo -u tab -H timeout 8 paplay /tmp/tone.wav &) ; heard; sleep 3
echo "-- ALSA default (aplay)"; (sudo -u tab -H timeout 8 aplay -q /tmp/tone.wav 2>&1 | head -5 &); heard; sleep 3
echo "@@ audacious plugins"; dpkg -L audacious-plugins | grep -i output; 
cat > /tmp/s.sh <<'S'
cd ~; export LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=XFCE
heard() { timeout 6 parec -s 127.0.0.1 -d OpenSL_ES_sink.monitor --format=s16le --rate=44100 --channels=2 > ~/h.raw 2>/dev/null; python3 -c "
import array,os;a=array.array('h');d=open(os.path.expanduser('~/h.raw'),'rb').read();a.frombytes(d[:len(d)//2*2]);print('   heard:',max(map(abs,a)) if a else 'nothing')"; }
look() { sleep ${3:-9}; w=$(xdotool search --onlyvisible --class "$2" 2>/dev/null | while read x; do echo "$(xdotool getwindowgeometry --shell $x | sed -n 's/^WIDTH=//p;s/^HEIGHT=//p' | paste -sd' ' | awk '{print $1*$2}') $x"; done | sort -n | tail -1 | cut -d' ' -f2); if [ -z "$w" ]; then echo "[$1] no window"; else import -window $w w.png; echo "[$1] brightness $(convert w.png -colorspace Gray -format '%[fx:int(100*mean)]' info:)%"; fi; }
gsettings set org.gnome.desktop.interface color-scheme prefer-dark
echo "-- audacious"; audacious -V /tmp/tone.wav > aud.log 2>&1 & sleep 7; heard; look "audacious Qt6" audacious 1; import -window root aud.png; grep -iE "output|pulse|pipewire|alsa|error" aud.log | sort | uniq -c | head -20; grep -i output ~/.config/audacious/config; pkill audacious; sleep 1
for x in "mousepad GTK3|mousepad|mousepad" "zenity GTK4|zenity --info --text=hello|zenity" "gnome-text-editor adw|gnome-text-editor|gnome-text-editor" "vlc Qt5|vlc --no-qt-privacy-ask|vlc" "kcalc Qt6|kcalc|kcalc"; do IFS='|' read n c k <<< "$x"; $c >/dev/null 2>&1 & p=$!; look "$n" "$k"; import -window root "app-${k}.png"; kill $p; sleep 1; done
S
apt-get -y -qq install --no-install-recommends gnome-text-editor kcalc vlc-plugin-base vlc-bin vlc 2>&1 | grep -iE "^E:|unable"; dpkg-query -W -f='${Package} ${Version}\n' 'qt6-gtk-platformtheme' 'qt5-gtk-platformtheme' 'libqt6gui6' 'libqt5gui5*' 'plasma-integration' 2>/dev/null
cat > /tmp/u.sh <<'U'
cd ~; export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u) DISPLAY=:9 LANG=en_US.UTF-8 XDG_SESSION_TYPE=x11 GDK_BACKEND=x11; rm -rf "$XDG_RUNTIME_DIR"; mkdir -p -m 700 "$XDG_RUNTIME_DIR"; (Xvfb :9 -screen 0 1400x900x24 >/dev/null 2>&1 &); sleep 2
timeout 240 dbus-run-session -- bash -c "startxfce4 >/dev/null 2>&1 & sleep 14; bash /tmp/s.sh" 2>&1 | grep -vE "dbus-daemon|WARNING|pw.conf|fuse|fallback|control socket|^$" | head -70
U
chmod 755 /tmp/*.sh; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix
echo "@@ programs in the desktop"; sudo -u tab -H bash /tmp/u.sh; pkill -u tab
echo "@@ hidden files: symbols that decide it"; for b in /usr/bin/thunar /usr/bin/xfdesktop; do echo "$b $(readlink -f $b)"; nm -D $(readlink -f $b) | grep -E "is_hidden|is_backup|standard"; ldd $(readlink -f $b) | grep -E "thunar|libgio"; done; for l in $(ldd $(readlink -f /usr/bin/thunar) | grep -oE "/[^ ]*(thunar|exo|xfce)[^ ]*"); do nm -D $l | grep -q "is_hidden" && echo "$l uses is_hidden"; done; thunar --version | head -1
grep -rl . /usr/share/dbus-1/services 2>/dev/null | xargs grep -lE "Thunar|thunar" | while read f; do echo "--- $f"; cat $f; done
cd /home/tab; for f in aud.png app-*.png; do convert $f -resize 50% -quality 65 /tmp/${f%.png}.jpg; echo "@@@ ${f%.png}"; base64 -w 3000 /tmp/${f%.png}.jpg; echo "@@@ end"; done
