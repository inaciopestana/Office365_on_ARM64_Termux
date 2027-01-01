#!/bin/bash
# Test only: Samsung DeX, installed with scrcpy, in a simulated Termux with root and a simulated Adreno. "$1": new | old = the published version first, with scrcpy and Termux:VA put there by hand
set -u; export DEBIAN_FRONTEND=noninteractive; CASE=$1; W=$PWD
apt-get -y -qq install --no-install-recommends curl tar unzip busybox-static mksh xvfb x11-utils sudo procps kmod dbus-x11 xz-utils python3 >/dev/null 2>&1
mknod -m 666 /dev/kgsl-3d0 c 1 3; sysctl -q -w kernel.apparmor_restrict_unprivileged_userns=0
P=/data/data/com.termux/files; mkdir -p $P/usr/bin $P/usr/tmp $P/home /system/bin /data/local /data/media/0 /storage/emulated/0
useradd -M -d $P/home -s /bin/bash termux; echo 'termux ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/termux
ln -s /usr/bin/busybox $P/usr/bin/busybox; ln -s /usr/bin/tar $P/usr/bin/tar; ln -s /bin/mksh /system/bin/sh; ln -s /bin/dash $P/usr/bin/sh
f() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod 755 "$1"; }
f $P/usr/bin/su '[ "$1" = -c ] && shift; exec sudo -n env -u TAB_NAME -u TMPDIR PATH=/system/bin:/usr/sbin:/usr/bin:/sbin:/bin /system/bin/sh -c "$1"'
f $P/usr/bin/pulseaudio 'exit 0'; f $P/usr/bin/curl 'case "$*" in *lfdevs/termux-va*) echo "$*" >> /tmp/asked; exit 22 ;; esac; exec /usr/bin/curl "$@"'; f /system/bin/getprop 'case $1 in ro.product.model) echo SM-X710 ;; persist.sys.timezone) echo America/Sao_Paulo ;; esac'
f /system/bin/pm 'echo package:/data/app/x11.apk'; f /system/bin/am 'echo "Broadcast completed: result=2, data=Done"'; f /system/bin/wm 'echo "Physical size: 1600x2560"'; f /system/bin/getenforce 'echo Permissive'; f /system/bin/appops 'exit 0'; f /system/bin/settings 'exit 0'
f /system/bin/app_process 'mkdir -p /tmp/.X11-unix; mount --bind "$TMPDIR/.X11-unix" /tmp/.X11-unix; exec Xvfb :0 -ac -screen 0 1600x1000x24'
# Termux's dpkg: the real package is opened, and its two programs for Android are replaced by pretend ones
cat > $P/usr/bin/dpkg <<'D'
#!/bin/sh
case $1 in
  -i) t=$(mktemp -d); /usr/bin/dpkg-deb -x "$2" "$t" || exit 1; cp "$t"/data/data/com.termux/files/usr/bin/* /data/data/com.termux/files/usr/bin/
      cp /tmp/fake-va /data/data/com.termux/files/usr/bin/termux-va; cp /tmp/fake-probe /data/data/com.termux/files/usr/bin/tva-probe; /usr/bin/dpkg-deb -f "$2" Version > /data/data/com.termux/files/home/.va-version; echo "$(date +%T) dpkg -i $2" >> /tmp/dpkg.log ;;
  *) exec /usr/bin/dpkg "$@" ;;
esac
D
f $P/usr/bin/dpkg-query 'case "$*" in *termux-va*) cat /data/data/com.termux/files/home/.va-version 2>/dev/null ;; *) exec /usr/bin/dpkg-query "$@" ;; esac'
cat > /tmp/fake-va <<'D'
#!/usr/bin/python3
import os, socket, time
d = os.environ["TMPDIR"] + "/termux-va"; time.sleep(4); os.chmod(d, 0o1777); p = d + "/termux-va.sock"
if os.path.exists(p): os.unlink(p)
s = socket.socket(socket.AF_UNIX); s.bind(p); os.chmod(p, 0o666); s.listen(5)
while True: c, _ = s.accept(); c.sendall(b"decoder"); c.close()
D
cat > /tmp/fake-probe <<'D'
#!/usr/bin/python3
import socket, sys
s = socket.socket(socket.AF_UNIX); s.settimeout(3); s.connect(sys.argv[1]); sys.exit(s.recv(9) != b"decoder")
D
chmod 755 /tmp/fake-va /tmp/fake-probe $P/usr/bin/dpkg
git config --global --add safe.directory "$W"
put() { rm -rf "${P:?}/home/repo"; mkdir -p $P/home/repo; if [ "$1" = old ]; then git fetch -q --depth 1 origin 55a9b46af38bf1c7f53c3613f4a4e03b9dc96ae5; git archive FETCH_HEAD | tar -x -C $P/home/repo; echo "published before: $(git rev-parse --short FETCH_HEAD)"; else for d in office scripts docs config README.md setup.sh mesa apk patches scrcpy termux-va; do cp -r "$W/$d" $P/home/repo/; done; fi; chown -R termux $P; }
R=/data/local/ubuntu/rootfs; S=$P/home/ubuntu-chroot.sh
T="sudo -u termux -H env -i HOME=$P/home PREFIX=$P/usr TMPDIR=$P/usr/tmp PATH=$P/usr/bin:/usr/bin:/bin TERM=xterm"
inst() { $T UBUNTU_USER=maria UBUNTU_PASS=segredo OFFICE_APPS=none APPS=$1 OFFICE_LANG=en-US KB=us LOOK=plain NO_START=1 sh $P/home/repo/scripts/termux/install-all.sh < /dev/null > /tmp/inst.log 2>&1; echo "install-all exit $? $(date +%T)"
  grep -aE "^####|Termux:VA|scrcpy|DeX|Graphics|STOPPED|ERROR|WARN|warning:|^E:|^W:" /tmp/inst.log | grep -v "update-alternatives\|internal storage" | cut -c1-200; }
look() { ls -l $R/usr/local/bin $R/usr/local/share/applications $R/usr/local/share/tab-chroot | grep -E "samsung|scrcpy"; }
if [ $CASE = old ]; then echo "@@ the published version"; put old; inst xclip,scrcpy; look; fi
echo "@@ this version"; put new; inst xclip,scrcpy; look; echo "@@ again: nothing to do"; inst xclip,scrcpy | grep -v "^##"; grep -ac "scrcpy already installed" /tmp/inst.log
echo "@@ refresh puts the new version in place"; echo "# changed" >> $P/home/repo/scripts/chroot/samsung-dex; inst xclip,scrcpy | grep -v "^##"; tail -1 $R/usr/local/bin/samsung-dex; put new; inst xclip,scrcpy | grep -v "^##"; cmp $R/usr/local/bin/samsung-dex $W/scripts/chroot/samsung-dex && echo same
chroot $R dpkg-query -W python3-gi gir1.2-gtk-3.0 python3
echo "@@ start"; $T $P/usr/bin/start < /dev/null > /tmp/d.log 2>&1 & sleep 36
chroot $R apt-get -y -qq install --no-install-recommends imagemagick xdotool xterm x11-utils >/dev/null 2>&1
python3 - <<'Y'
import socket,struct,fcntl
fcntl.ioctl(socket.socket(socket.AF_INET,socket.SOCK_DGRAM),0x8916,struct.pack('16sHH4s8s',b'lo:1',socket.AF_INET,0,socket.inet_aton('192.168.77.5'),b''))
Y
mkdir -p $R/tmp/realscr; cp $W/.github/revtest/realscr/* $R/tmp/realscr/; chmod -R a+rwX $R/tmp/realscr; chmod 755 $R/tmp/realscr/adb; F=$R/tmp/fake; mkdir -p $F/bin; cp $W/.github/revtest/dex/*.py $F/; cp $W/.github/revtest/dex/adb $W/.github/revtest/dex/scrcpy $F/bin/; chmod 755 $F/bin/*
echo 5555 > $F/port; echo 0 > $F/uid; printf '29\n110500\n\n10\n' > $F/version; echo dexforpc > $F/feature; echo "  --grab-keyboard" > $F/help; : > $F/overlay; echo 0 > $F/locked; : > $F/root; echo 5 > $F/secs; for x in mode adb unauth calls state set size faded; do : > $F/$x; done
printf 'IP do SM-G9600\nlocal=192.168.77.5' > $F/topic-user; printf 'KeepADB\n{"method":"wlan-adb","active":true,"endpoint":"192.168.77.5:37123"}' > $F/topic-keep; chmod -R a+rwX $F
cat > $R/tmp/in.sh <<'L'
export B=/tmp/fake; p=$(pgrep -n -u maria -x xfce4-panel); tr '\0' '\n' < /proc/$p/environ | grep -E "^(DISPLAY|DBUS_SESSION_BUS_ADDRESS|XDG_[A-Z_]*|LANG|PATH|MESA[A-Z_]*)=" | sed 's/=\(.*\)/="\1"/' > /tmp/e; set -a; . /tmp/e; set +a
python3 - <<'Y'
import gi; gi.require_version("Gio","2.0"); from gi.repository import Gio
for n in ("samsung-dex","scrcpy"):
    a=Gio.DesktopAppInfo.new(n+".desktop"); print("  menu:", n, a and (a.get_name(), a.get_commandline(), a.should_show(), a.get_icon().to_string()))
Y
python3 $B/serve.py $B > $B/serve.log 2>&1 & sleep 1; export PATH=$B/bin:/usr/local/bin:$PATH
fresh() { for f in calls state set size adb; do : > $B/$f; done; }
go() { fresh; echo "=== $*"; timeout 90 samsung-dex "$@"; echo "code $?"; grep -v "display 21" $B/calls | sed 's/^/    /'; }
go 192.168.77.5; go http://192.168.77.5:8099/user; echo 37123 > $B/port; sleep 0.5; go http://192.168.77.5:8099/keep --size=2560x1600/213; go 192.168.77.5; echo 5555 > $B/port; sleep 0.5
echo "@@ a pretend S25: no root"; echo "su: not found" > $B/uid; : > $B/root; mkdir -p ~/.config/tab-chroot
echo '{"last": "", "saved": [{"name": "S25", "address": "http://192.168.77.5:8099/user", "open": "dex", "root": false, "dex": "virtual"}, {"name": "screen", "address": "192.168.77.5:5555", "open": "mirror", "root": false, "dex": "virtual"}]}' > ~/.config/tab-chroot/samsung-dex.json
printf '37\n170000\n90000\n17\n' > $B/version; go S25; go screen; printf '36\n160500\n80500\n16\n' > $B/version; echo 2 > $B/locked; go S25; go S25 --apps=full --screen-off; go S25 --screen-off; echo "left in the phone: [$(cat $B/overlay)]"; go S25 --dex=pc; echo "used root $(wc -l < $B/root) times"
# the real scrcpy knows these options (without a phone it stops later, for another reason)
/usr/bin/scrcpy --grab-keyboard --new-display=1920x1200/160 --vd-desktop-mode --no-vd-destroy-content --keep-active --mouse-bind=++++ --fullscreen -s 192.168.77.9:5555 2>&1 | head -6
printf '29\n110500\n\n10\n' > $B/version; echo 0 > $B/uid
echo "@@ the real scrcpy $(dpkg-query -W -f='${Version}' scrcpy), against the window manager of XFCE"
( export B=/tmp/realscr PATH=/tmp/realscr:$PATH SDL_AUDIO_DRIVER=dummy LIBGL_ALWAYS_SOFTWARE=1; cd $B; sed -i 's|../b/app/scrcpy|/usr/bin/scrcpy --render-driver=software|' keys.sh; xterm -title other -e sleep 300 & sleep 2
  . ./keys.sh grab --fullscreen --grab-keyboard; for k in a alt+Tab super alt+F4 F5 ctrl+1 alt+F2 ctrl+alt+l; do press $k; done; st; press alt+f; sleep 1; st; press alt+Tab; sleep 1; st; kill $P; wait $P 2>/dev/null; grep -iE "error" out-grab.txt | head -5
  : > server.log; . ./keys.sh dark --display-id=0 --turn-screen-off --keep-active; echo "  $(cat keys.log)"; kill $P; tail -1 server.log | cut -c1-200 )
echo "@@ the window, from the menu"; fresh; mkdir -p ~/.config/tab-chroot; echo '{"last": "192.168.77.5:5555", "saved": [{"name": "My S9", "address": "http://192.168.77.5:8099/user"}]}' > ~/.config/tab-chroot/samsung-dex.json
python3 -c 'import gi; from gi.repository import Gio; Gio.DesktopAppInfo.new("samsung-dex.desktop").launch([], None)'; sleep 5; w=$(xdotool search --onlyvisible --class samsung-dex | tail -1); xdotool getwindowname $w; xprop -id $w WM_CLASS; import -window root /tmp/w1.png; w0=1; xdotool mousemove 948 538 click 1; sleep 1.5; import -window root /tmp/w2.png; echo "  window: $(xdotool search --onlyvisible --name '^Change$' | wc -l)"; xdotool key Tab Tab space; sleep 0.5; import -window root /tmp/w3.png; xdotool key shift+Tab Return; sleep 1; cat ~/.config/tab-chroot/samsung-dex.json; echo; echo '{"last": "192.168.77.5:5555", "saved": []}' > ~/.config/tab-chroot/samsung-dex.json; xdotool mousemove 660 483 click 1; sleep 0.3; xdotool key Return; sleep 1.2; sleep 4; echo "  while DeX is open, its window: $(xdotool search --onlyvisible --class samsung-dex | wc -l)"; sleep 8; grep -v "display 21" $B/calls; pgrep -af bin/samsung-dex || echo "  closed"
ls -l ~/.config/tab-chroot ~/.cache/tab-chroot; convert /tmp/w2.png /tmp/w3.png +append -gravity center -crop 2600x560+0-20 +repage -resize 1900x -colors 64 /tmp/w.png
L
chroot $R su - maria -c "bash /tmp/in.sh" 2>&1; echo "IMG $(base64 -w0 $R/tmp/w.png)"; true
