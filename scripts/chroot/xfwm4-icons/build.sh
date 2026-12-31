#!/bin/sh
# Builds xfwm4-icons.so for ARM64. Needs gcc (on an ARM64 Ubuntu) or gcc-aarch64-linux-gnu (elsewhere).
set -e
cd "$(dirname "$0")"
CC=aarch64-linux-gnu-gcc; command -v $CC >/dev/null || CC=gcc
$CC -O2 -Wall -Wextra -Wno-cast-function-type -fPIC -shared -fvisibility=hidden -s -Wl,-z,max-page-size=65536 -Wl,--build-id=none -Wl,-z,now \
  -o xfwm4-icons.so xfwm4-icons.c
