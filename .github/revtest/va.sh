#!/bin/bash
# Test only: Termux:VA and scrcpy in a simulated Termux with root and a simulated Adreno. "$1": new | old = the published version first, with scrcpy and Termux:VA put there by hand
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
put() { rm -rf "${P:?}/home/repo"; mkdir -p $P/home/repo; if [ "$1" = old ]; then git fetch -q --depth 1 origin main; git archive FETCH_HEAD | tar -x -C $P/home/repo; echo "main is $(git rev-parse --short FETCH_HEAD)"; else for d in office scripts docs config README.md setup.sh mesa apk patches scrcpy termux-va; do cp -r "$W/$d" $P/home/repo/; done; fi; chown -R termux $P; }
R=/data/local/ubuntu/rootfs; S=$P/home/ubuntu-chroot.sh
T="sudo -u termux -H env -i HOME=$P/home PREFIX=$P/usr TMPDIR=$P/usr/tmp PATH=$P/usr/bin:/usr/bin:/bin TERM=xterm"
inst() { $T UBUNTU_USER=maria UBUNTU_PASS=segredo OFFICE_APPS=none APPS=$1 OFFICE_LANG=en-US KB=us LOOK=plain NO_START=1 sh $P/home/repo/scripts/termux/install-all.sh < /dev/null > /tmp/inst.log 2>&1; echo "install-all exit $? $(date +%T)"
  grep -aE "^####|Termux:VA|scrcpy|Graphics|STOPPED|ERROR|WARN|warning:|^E:|^W:" /tmp/inst.log | grep -v "update-alternatives\|internal storage" | cut -c1-200; }
if [ $CASE = old ]; then
  echo "@@ the published version, and what the owner did by hand"; put old; inst xclip
  curl -fsSL -o /tmp/va.deb https://github.com/lfdevs/termux-va/releases/download/0.1.0/termux-va_0.1.0_aarch64.deb; $T dpkg -i /tmp/va.deb; : > /tmp/dpkg.log
  cp "$W/scrcpy/scrcpy_5.2_ubuntu26.04_arm64.deb" $R/root/; $T su -c "sh $S run apt-get install -y -qq /root/scrcpy_5.2_ubuntu26.04_arm64.deb" </dev/null 2>&1 | tail -2
fi
echo "@@ this version"; put new; inst xclip,scrcpy; cat /tmp/dpkg.log 2>/dev/null
echo "@@ again: nothing to do"; inst xclip,scrcpy | grep -v "^##"; cat /tmp/dpkg.log 2>/dev/null
ls -l $R/usr/local/bin | grep scrcpy; ls -l $R/usr/local/share/applications $R/usr/local/share/tab-chroot | grep scrcpy; chroot $R dpkg-query -W scrcpy adb zenity; chroot $R apt-cache policy scrcpy | head -12
chroot $R dpkg -V scrcpy; echo "verified"
echo "  asked GitHub for Termux:VA: $(cat /tmp/asked 2>/dev/null | wc -l) times"
echo "@@ start"
cat > /tmp/in.sh <<'L'
echo "  socket seen in Ubuntu: $(ls -l /tmp/termux-va/ | grep sock)"
p=$(pgrep -n -u maria -x xfce4-panel); tr '\0' '\n' < /proc/$p/environ | grep -E "^(DISPLAY|DBUS_SESSION_BUS_ADDRESS|XDG_[A-Z_]*|LANG|PATH|MESA[A-Z_]*)=" | sed 's/=\(.*\)/="\1"/' > /tmp/e; set -a; . /tmp/e; set +a
python3 -c 'import socket; s=socket.socket(socket.AF_UNIX); s.connect("/tmp/termux-va/termux-va.sock"); print("  answer as the user of Ubuntu:", s.recv(9))'
echo "  program: $(command -v scrcpy), $(command -v scrcpy-va)"; scrcpy --version | head -3; scrcpy-va --version 2>&1 | head -1
python3 - <<'Y'
import gi; gi.require_version("Gio","2.0"); from gi.repository import Gio
for n in ("scrcpy","scrcpy-console"):
    a=Gio.DesktopAppInfo.new(n+".desktop"); print("  menu:", n, a and (a.get_commandline(), a.should_show(), a.get_icon().to_string() if a.get_icon() else None))
Y
adb devices 2>&1 | tail -3
L
$T $P/usr/bin/start < /dev/null > /tmp/d.log 2>&1 & sleep 1; echo "  after 1 s: $(ls -a $P/usr/tmp/termux-va | tr '\n' ' ')"; sleep 34
cp /tmp/in.sh $R/tmp/in.sh; chroot $R apt-get -y -qq install --no-install-recommends python3-gi >/dev/null 2>&1; tail -3 /tmp/d.log; chroot $R timeout -k 5 60 su - maria -c "bash /tmp/in.sh"
echo "@@ the command, with pretend devices"
mv $R/usr/bin/scrcpy $R/usr/bin/scrcpy.real; mv $R/usr/bin/adb $R/usr/bin/adb.real; mv $R/usr/bin/zenity $R/usr/bin/zenity.real
cat > $R/usr/bin/scrcpy <<'D'
#!/bin/sh
echo "    scrcpy [$*] ANDROID_SERIAL=${ANDROID_SERIAL:-} $(env | grep -E '^(SDL_|TERMUX_VA|LIBVA|MESA_LOADER|SCRCPY_V|LD_PRELOAD)' | sort | paste -sd' ')" | tee -a /tmp/scrcpy.calls
[ ! -e /tmp/fail ] || { echo "INFO: x"; echo "ERROR: Could not find any ADB device"; exit 1; }
D
cat > $R/usr/bin/adb <<'D'
#!/bin/sh
s=; [ "$1" != -s ] || { s=$2; shift 2; }
case "$1" in
  devices) echo "List of devices attached"; cat /tmp/devs; echo ;;
  start-server) ;;
  connect) case $2 in 10.0.0.9:5555) printf '10.0.0.9:5555\tdevice\n' >> /tmp/devs; echo "connected to $2" ;; 10.0.0.8:5555) printf '10.0.0.8:5555\tunauthorized\n' >> /tmp/devs; echo "connected to $2" ;; *) echo "failed to connect to '$2': Connection refused" ;; esac ;;
  shell) case "$*" in *boot_id*) case $s in emulator-5554|127*) cat /tmp/boot; uname -r ;; *) echo 11111111-2222-3333-4444-555555555555; echo 4.9.186 ;; esac ;; *model*) echo "Model-$s" ;; esac ;;
esac
D
cat > $R/usr/bin/zenity <<'D'
#!/bin/sh
echo "    zenity $(echo "$*" | tr '\n' ' ')" >> /tmp/zen.calls
case $1 in --entry) [ ! -e /tmp/cancel ] && [ -s /tmp/answers ] || exit 1; head -n1 /tmp/answers; tail -n +2 /tmp/answers > /tmp/z/rest; cat /tmp/z/rest > /tmp/answers ;; --list) cat > /dev/null; echo 10.0.0.7:5555 ;; esac
D
chmod 755 $R/usr/bin/scrcpy $R/usr/bin/adb $R/usr/bin/zenity; cat /proc/sys/kernel/random/boot_id > $R/tmp/boot; mkdir -m 777 $R/tmp/z
t() { # t <title> <devices> <arguments>
  echo "  -- $1"; printf "$2" > $R/tmp/devs; chmod 666 $R/tmp/devs; rm -f $R/tmp/zen.calls $R/tmp/scrcpy.calls; shift 2; chroot $R timeout 60 su - maria -c "scrcpy $*" 2>&1; echo "    exit $?"; cat $R/tmp/zen.calls 2>/dev/null; case "$*" in --window*) cat $R/tmp/scrcpy.calls 2>/dev/null ;; esac; }
me='emulator-5554\tdevice\n'; o1='10.0.0.5:5555\tdevice\n'; o2='10.0.0.7:5555\tdevice\n'
t "this one and another" "$me$o1" --no-audio; t "only this one" "$me"; t "none" ""; t "two others" "$me$o1$o2"; t "-s" "$me$o1" -s emulator-5554; t "-s together" "$me$o1" -s10.0.0.5:5555 --no-audio; t "--tcpip" "$me$o1" --tcpip=10.0.0.5
: > $R/tmp/boot; t "boot id that cannot be read" "$me$o1"; cat /proc/sys/kernel/random/boot_id > $R/tmp/boot
t "menu: another is connected" "$me$o1" --window; t "menu: two others" "$me$o1$o2" --window --no-audio
ans() { printf '%s\n' "$@" > $R/tmp/answers; chmod 666 $R/tmp/answers; }
ans 'bad;name' 10.0.0.1 10.0.0.8 10.0.0.9; t "menu: wrong address, refused, not allowed, and then right" "$me" --window; cat $R/home/maria/.config/tab-chroot/scrcpy-address
ans x; : > $R/tmp/cancel; t "menu: cancelled" "$me" --window; rm $R/tmp/cancel
: > $R/tmp/fail; t "menu: scrcpy fails" "$me$o1" --window; rm $R/tmp/fail
look() { echo "  [$1]"; ps -eo pid,ppid,stat,lstart,blocked,ignored,args | grep -a "termux-va" | grep -v grep | cut -c1-200; ls -la $P/usr/tmp/termux-va; }
look "before the stop"; echo "@@ Termux:VA stops: the processor decodes"; pkill -x termux-va; sleep 1; look "after the stop"; rm $P/usr/tmp/termux-va/termux-va.sock; t "without the socket" "$me$o1"
echo "@@ Termux makes its temporary folder again"; rm -rf $P/usr/tmp/termux-va; $T chroot-video; sleep 2; look "2 s later"; sleep 8; look "10 s later"; echo "  before: $(ls $R/tmp/termux-va | wc -l) files in Ubuntu"; $T su -c "sh $S run ls -l /tmp/termux-va" < /dev/null 2>&1 | tail -3; grep -c termux-va /proc/mounts
t "back" "$me$o1"
for x in scrcpy adb zenity; do mv -f $R/usr/bin/$x.real $R/usr/bin/$x; done
echo "@@ the desktop closes"; chroot $R su - maria -c 'set -a; . /tmp/e; set +a; timeout 20 xfce4-session-logout --logout' >/dev/null 2>&1; sleep 14; tail -2 /tmp/d.log; echo "mounts left: $(grep -c /data/local/ubuntu /proc/mounts); Termux:VA running: $(pgrep -c -x termux-va)"; ls $P/usr/tmp/termux-va
echo "@@ start again reuses it"; a=$(pgrep -x termux-va); $T chroot-video; sleep 4; echo "same process: $([ "$a" = "$(pgrep -x termux-va)" ] && echo yes)"
echo "@@ without the package"; rm $P/usr/bin/termux-va-start; $T chroot-video; echo "exit $?"; true
