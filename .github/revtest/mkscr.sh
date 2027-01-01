# builds the scrcpy package twice, in two folders, and prints it
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq --no-install-recommends git curl ca-certificates gcc pkg-config meson ninja-build dpkg-dev libsdl3-dev libavcodec-dev libavdevice-dev libavformat-dev libavutil-dev libswresample-dev libusb-1.0-0-dev libdrm-dev binutils >/dev/null 2>&1 || exit 1
git config --global --add safe.directory '*'; D=$PWD; for n in 1 2; do mkdir /tmp/o$n; (cd /tmp/o$n; bash $D/scrcpy/build.sh 2>&1 | tail -2) || exit 1; done
F=scrcpy_5.2_ubuntu26.04_arm64.deb; sha256sum /tmp/o?/$F; for n in 1 2; do dpkg-deb -R /tmp/o$n/$F /tmp/x$n; done; diff -r /tmp/x1 /tmp/x2 && echo "the two builds are equal inside"
cat /tmp/x1/DEBIAN/control; dpkg-deb -R scrcpy/$F /tmp/x0; (cd /tmp/x0; find . -type f | sort) > a; (cd /tmp/x1; find . -type f | sort) > b; diff a b; cmp /tmp/x0/usr/share/scrcpy/scrcpy-server /tmp/x1/usr/share/scrcpy/scrcpy-server && echo "same server"
apt-get install -y -qq /tmp/o1/$F >/dev/null 2>&1; scrcpy --version | head -1; scrcpy --help | grep -A4 grab-keyboard; ldd /usr/bin/scrcpy | grep "not found"
echo "DEBBEGIN"; base64 -w 3000 /tmp/o1/$F; echo "DEBEND"
