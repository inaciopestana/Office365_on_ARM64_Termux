#!/bin/sh
# Builds inkscape-scale.so for ARM64. Needs gcc (on an ARM64 Ubuntu) or gcc-aarch64-linux-gnu (elsewhere), and the headers of libgtk-3-dev.
# Only headers are used: Inkscape already has GTK loaded when this runs.
set -e
cd "$(dirname "$0")"
CC=aarch64-linux-gnu-gcc; command -v $CC >/dev/null || CC=gcc
# without the general header folder of this computer, which is of another processor when it is not ARM64
FLAGS=$(pkg-config --cflags gtk+-3.0 | tr ' ' '\n' | grep -vE '^-I/usr/include(/[a-z0-9_]+-linux-gnu)?$' | tr '\n' ' ')
$CC -O2 -Wall -Wextra -Wno-cast-function-type -fPIC -shared -fvisibility=hidden $FLAGS -s -Wl,-z,max-page-size=65536 -Wl,--build-id=none -Wl,-z,lazy \
  -o inkscape-scale.so inkscape-scale.c
