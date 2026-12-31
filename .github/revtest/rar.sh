#!/bin/bash
# Test only: which program File Roller uses for each kind of file
set -u; export W=$PWD DEBIAN_FRONTEND=noninteractive
apt-get -y -qq install --no-install-recommends file-roller xvfb dbus-x11 strace curl binutils adwaita-icon-theme zip tar xdotool imagemagick >/dev/null 2>&1
curl -fsSL https://codeload.github.com/markokr/rarfile/tar.gz/refs/heads/master | tar -xz -C /tmp; F=/tmp/rarfile-master/test/files
strings -n 4 /usr/bin/file-roller | grep -iE "rar\.so|7zip|p7zip|^7z|unrar|unar$|lsar" | sort -u | tr '\n' ' '; echo; dpkg-query -W -f='${Package} ${Version} | Depends: ${Depends} | Recommends: ${Recommends} | Suggests: ${Suggests}\n' file-roller
mkdir -p /tmp/w; cp $F/rar5-solid.rar $F/rar3-solid.rar $F/rar5-psw.rar /tmp/w/; cd /tmp/w
go() { echo "@@ $1"; for a in *.*; do rm -rf /tmp/out; mkdir -m 777 /tmp/out; timeout 12 strace -f -e trace=execve -o /tmp/st file-roller --extract-to=/tmp/out /tmp/w/$a > /tmp/fr 2>&1; echo "  $a: exit $? files $(find /tmp/out -type f | wc -l); ran: $(grep -oE 'execve\("[^"]*", \[[^]]*\]' /tmp/st | grep -v file-roller | grep -E "7z|rar|tar|unar" | grep -v 'ENOENT' | sed 's/execve//' | sort -u | head -3 | tr '\n' ' ' | cut -c1-200)"; done; }
cat > /tmp/run.sh <<'R'
export DISPLAY=:9; (Xvfb :9 >/dev/null 2>&1 &); sleep 2; . /tmp/fn; 
TAB_USER=tab ASSUME_YES=1 KB=br APPS=7zip bash $W/scripts/chroot/tab-apps apps 2>&1 | grep -E "^==>|WARN|ERROR"; TAB_USER=tab ASSUME_YES=1 KB=br APPS=7zip bash $W/scripts/chroot/tab-apps apps 2>&1 | grep -cE "WARN|ERROR"; ls -lL /usr/lib/p7zip/Codecs; (cd /tmp/w; echo oi > a.txt; 7z a s.7z a.txt >/dev/null; zip -q z.zip a.txt; rm a.txt); go "with the item 7zip"
echo "@@ password asked on the screen"; rm -rf /tmp/out; mkdir /tmp/out; file-roller --extract-to=/tmp/out /tmp/w/rar5-psw.rar >/dev/null 2>&1 & sleep 8; xdotool type password; xdotool key Return; sleep 5; find /tmp/out -type f; import -window root -resize 50% /tmp/pw.jpg
echo "@@ again, as if 7zip had been installed by hand before"; unlink /usr/lib/p7zip/Codecs/Rar.so; rmdir /usr/lib/p7zip/Codecs /usr/lib/p7zip; TAB_USER=tab ASSUME_YES=1 KB=br APPS=7zip bash $W/scripts/chroot/tab-apps apps 2>&1 | grep -E "WARN|ERROR"; ls -l /usr/lib/p7zip/Codecs
R
declare -f go > /tmp/fn; timeout 400 dbus-run-session -- bash /tmp/run.sh 2>&1 | grep -v WARN; for a in *.rar; do rm -rf /tmp/o; 7z x -y -ppassword -o/tmp/o $a >/tmp/z 2>&1; echo "7z x $a: exit $? files $(find /tmp/o -type f | wc -l)"; done; pkill Xvfb; echo '@@@ pw'; base64 -w 3000 /tmp/pw.jpg; echo '@@@ end'; true
