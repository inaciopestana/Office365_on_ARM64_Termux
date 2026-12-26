#!/bin/sh
# Builds audacious-tray.so for ARM64. Needs gcc (on an ARM64 Ubuntu) or gcc-aarch64-linux-gnu (elsewhere), and the headers of libgtk-3-dev.
# Only headers are used: small empty libraries stand for GTK's, so that the real ones are loaded together with this one.
set -e
CC=aarch64-linux-gnu-gcc; command -v $CC >/dev/null || CC=gcc
# without the general header folder of this computer, which is of another processor when it is not ARM64
FLAGS=$(pkg-config --cflags gtk+-3.0 | tr ' ' '\n' | grep -vE '^-I/usr/include(/[a-z0-9_]+-linux-gnu)?$' | tr '\n' ' ')
T=$(mktemp -d); trap 'rm -rf "${T:?}"' EXIT
for l in gtk-3.so.0 gdk-3.so.0 gdk_pixbuf-2.0.so.0 gobject-2.0.so.0 glib-2.0.so.0; do $CC -shared -nostdlib -Wl,-soname,lib$l -o "$T/lib$l" -x c /dev/null; done
$CC -O2 -Wall -Wextra -Wno-cast-function-type -Wno-pedantic -fPIC -shared -fvisibility=hidden $FLAGS -s -Wl,-z,max-page-size=65536 -Wl,--build-id=none -Wl,-z,now \
  -o audacious-tray.so audacious-tray.c -Wl,--no-as-needed "$T"/lib*.so.0
