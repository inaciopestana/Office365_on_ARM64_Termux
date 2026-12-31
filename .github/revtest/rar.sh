#!/bin/bash
# Test only: which program File Roller uses for each kind of file
set -u; export DEBIAN_FRONTEND=noninteractive
apt-get -y -qq install --no-install-recommends file-roller xvfb dbus-x11 strace curl binutils adwaita-icon-theme zip tar xdotool >/dev/null 2>&1
curl -fsSL https://codeload.github.com/markokr/rarfile/tar.gz/refs/heads/master | tar -xz -C /tmp; F=/tmp/rarfile-master/test/files
strings -n 4 /usr/bin/file-roller | grep -iE "rar\.so|7zip|p7zip|^7z|unrar|unar$|lsar" | sort -u | tr '\n' ' '; echo; dpkg-query -W -f='${Package} ${Version} | Depends: ${Depends} | Recommends: ${Recommends} | Suggests: ${Suggests}\n' file-roller
mkdir -p /tmp/w; cp $F/rar5-solid.rar $F/rar3-solid.rar $F/rar5-psw.rar /tmp/w/; cd /tmp/w
go() { echo "@@ $1"; for a in *.*; do rm -rf /tmp/out; mkdir -m 777 /tmp/out; timeout 12 strace -f -e trace=execve -o /tmp/st file-roller --extract-to=/tmp/out /tmp/w/$a > /tmp/fr 2>&1; echo "  $a: exit $? files $(find /tmp/out -type f | wc -l); ran: $(grep -oE 'execve\("[^"]*", \[[^]]*\]' /tmp/st | grep -v file-roller | grep -E "7z|rar|tar|unar" | grep -v 'ENOENT' | sed 's/execve//' | sort -u | head -3 | tr '\n' ' ' | cut -c1-200)"; done; }
cat > /tmp/run.sh <<'R'
export DISPLAY=:9; (Xvfb :9 >/dev/null 2>&1 &); sleep 2; . /tmp/fn; 
go "without 7-Zip"; apt-get -y -qq install --no-install-recommends 7zip >/dev/null 2>&1; (cd /tmp/w; echo oi > a.txt; 7z a s.7z a.txt >/dev/null; 7z a -psegredo -mhe=on e.7z a.txt >/dev/null; rm a.txt); go "with 7zip"; apt-get -y -qq install --no-install-recommends 7zip-rar >/dev/null 2>&1; go "with 7zip and 7zip-rar"
R
declare -f go > /tmp/fn; timeout 400 dbus-run-session -- bash /tmp/run.sh 2>&1 | grep -v WARN; for a in *.rar; do rm -rf /tmp/o; 7z x -y -ppassword -o/tmp/o $a >/tmp/z 2>&1; echo "7z x $a: exit $? files $(find /tmp/o -type f | wc -l)"; done; pkill Xvfb; true
