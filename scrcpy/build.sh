#!/bin/bash
# Builds the scrcpy package of this folder, on an ARM64 Ubuntu 26.04: bash build.sh. It leaves the .deb in the current folder.
#   sudo apt install git curl gcc pkg-config meson ninja-build dpkg-dev libsdl3-dev libavcodec-dev libavdevice-dev libavformat-dev libavutil-dev libswresample-dev libusb-1.0-0-dev libdrm-dev
set -euo pipefail
VERSION=5.2; REVISION=0local3; COMMIT=ac19d5fc07d4fa6c14afd90c9f882952f7a5b59b
# the part that runs on the other device: the official one, already built, with the sum that the source of scrcpy gives
SERVER_SHA256=24c077cb675b72adfa759e9d46a561585201a999fba172e196de85c71aae7e56
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; out="$PWD"; w="$(mktemp -d)"; trap 'rm -rf "${w:?}"' EXIT
git -c advice.detachedHead=false clone -q --depth 1 --branch "v$VERSION" https://github.com/Genymobile/scrcpy "$w/src"
[ "$(git -C "$w/src" rev-parse HEAD)" = "$COMMIT" ] || { echo "v$VERSION is not the expected commit" >&2; exit 1; }
for p in vaapi-device grab-keyboard; do git -C "$w/src" apply "$here/$p.patch"; done
curl -fsSL --retry 3 -o "$w/server" "https://github.com/Genymobile/scrcpy/releases/download/v$VERSION/scrcpy-server-v$VERSION"
echo "$SERVER_SHA256  $w/server" | sha256sum -c --quiet
cd "$w/src"
meson setup build --prefix=/usr --buildtype=release --strip -Db_lto=true -Dprebuilt_server="$w/server" > "$w/log" || { cat "$w/log"; exit 1; }
ninja -C build >> "$w/log" || { tail -n 40 "$w/log"; exit 1; }
DESTDIR="$w/pkg" meson install -C build >> "$w/log"
mkdir -p "$w/pkg/usr/share/doc/scrcpy" "$w/pkg/DEBIAN" "$w/debian"
cp LICENSE "$w/pkg/usr/share/doc/scrcpy/copyright"
[ ! -f "$w/pkg/usr/share/man/man1/scrcpy.1" ] || gzip -9n "$w/pkg/usr/share/man/man1/scrcpy.1"
cd "$w"; printf 'Source: scrcpy\n\nPackage: scrcpy\nArchitecture: arm64\n' > debian/control
depends="$(dpkg-shlibdeps -O -e"$w/pkg/usr/bin/scrcpy" 2>/dev/null | sed 's/^shlibs:Depends=//')"
cat > "$w/pkg/DEBIAN/control" <<C
Package: scrcpy
Version: $VERSION-$REVISION
Architecture: arm64
Maintainer: Build local <noreply@localhost>
Installed-Size: $(du -ks "$w/pkg/usr" | cut -f1)
Depends: adb, $depends
Section: utils
Priority: optional
Homepage: https://github.com/Genymobile/scrcpy
Description: Display and control your Android devices (unofficial arm64 build)
 scrcpy $VERSION built from the upstream v$VERSION tag for Ubuntu 26.04 arm64, with the
 official prebuilt server included, plus SCRCPY_VAAPI_DEVICE and --grab-keyboard.
C
dpkg-deb --root-owner-group --build "$w/pkg" "$out/scrcpy_${VERSION}_ubuntu26.04_arm64.deb"
