#!/bin/bash
# Test only: the test for the tablet, and closing RStudio
set -u; export DEBIAN_FRONTEND=noninteractive; W=$PWD; apt-get -y -qq install --no-install-recommends xfwm4 xvfb dbus-x11 xdotool x11-utils procps gcc libc6-dev adwaita-icon-theme fonts-dejavu-core fontconfig curl python3 psmisc >/dev/null 2>&1; S=/usr/local/share/tab-chroot; mkdir -p $S; cp scripts/chroot/chrome-launch scripts/chroot/electron-empty-write/electron-empty-write.so $S/; gcc -O2 -o /tmp/like-tablet .github/revtest/like-tablet.c
TAB_USER=tab ASSUME_YES=1 KB=br APPS=rstudio bash scripts/chroot/tab-apps apps 2>&1 | grep -E "^==>|WARN"; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix /mnt/sdcard/Download; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix /mnt/sdcard/Download; cp .github/revtest/rstudio-test.sh /mnt/sdcard/Download/
cat > /tmp/u.sh <<'U'
cd ~; export HOME=/home/tab XDG_RUNTIME_DIR=/tmp/runtime-x DISPLAY=:9 LANG=C.UTF-8 LIBGL_ALWAYS_SOFTWARE=1 PATH=/usr/local/bin:/usr/bin:/bin; mkdir -p -m 700 $XDG_RUNTIME_DIR; Xvfb :9 -screen 0 1400x900x24 >/dev/null 2>&1 & X=$!; sleep 2; xfwm4 >/dev/null 2>&1 &
live() { ps -u tab -o pid=,stat=,comm=,args= | grep -E " (rstudio|rsession|grep|chrome_crash)" | grep -v "Z\|ps -u" | cut -c1-120; }
/tmp/like-tablet bash /mnt/sdcard/Download/rstudio-test.sh | tr '\r' '\n' | grep -v "%$"; echo "@@ report"; cat /mnt/sdcard/Download/rstudio-test.txt; echo "@@ a second time, with it open"; bash /mnt/sdcard/Download/rstudio-test.sh
xdotool key ctrl+q; sleep 20; echo "@@ after Ctrl+Q, opened by the test:"; live
(rstudio > ~/rs.log 2>&1 &); sleep 25; xdotool key ctrl+q; for s in 2 5 10; do sleep $s; echo "@@ after Ctrl+Q, opened by our command, $s s more:"; live; done; kill $X
U
chmod 755 /tmp/u.sh /tmp/like-tablet; sudo -u tab timeout -k 5 300 dbus-run-session -- bash /tmp/u.sh > /tmp/o.txt 2>&1; grep -vE "dbus-daemon|xfconfd|^$" /tmp/o.txt; true
