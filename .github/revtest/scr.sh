# builds scrcpy with our patch and compares it with the package that the owner uses
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq --no-install-recommends git curl ca-certificates gcc pkg-config meson ninja-build dpkg-dev libsdl3-dev libavcodec-dev libavdevice-dev libavformat-dev libavutil-dev libswresample-dev libusb-1.0-0-dev libdrm-dev binutils >/dev/null 2>&1 || exit 1
git config --global --add safe.directory '*'; gcc --version | head -1
D=$PWD; mkdir /tmp/o; cd /tmp/o; bash $D/scrcpy/build.sh || exit 1
cp $D/.github/revtest/scr/given.deb g.deb; for x in g scrcpy_5.2_ubuntu26.04_arm64; do mkdir x-$x; dpkg-deb -R $x.deb x-$x; done
echo "== files"; (cd x-g; find . -type f | sort | xargs sha256sum) > a; (cd x-scrcpy*; find . -type f | sort | xargs sha256sum) > b; diff a b
echo "== control"; diff x-g/DEBIAN/control x-scrcpy*/DEBIAN/control
for x in x-g x-scrcpy_5.2_ubuntu26.04_arm64; do objdump -d --no-show-raw-insn $x/usr/bin/scrcpy | sed 's/^ *[0-9a-f]*:\t//' > $x.dis; sha256sum $x.dis; size $x/usr/bin/scrcpy | tail -1; strings -n 4 $x/usr/bin/scrcpy | sort > $x.str; done
echo "== instructions that differ: $(diff x-g.dis x-scrcpy*.dis | grep -c '^[<>]') of $(wc -l < x-g.dis)"; diff x-g.dis x-scrcpy*.dis | head -40; echo "== texts"; diff x-g.str x-scrcpy*.str | head -20
