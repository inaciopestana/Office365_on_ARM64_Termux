#!/bin/sh
# Builds thunar-hidden.so for ARM64. Needs gcc (on an ARM64 Ubuntu) or gcc-aarch64-linux-gnu (elsewhere).
set -e
CC=aarch64-linux-gnu-gcc; command -v $CC >/dev/null || CC=gcc
$CC -O2 -Wall -Wextra -fPIC -shared -fvisibility=hidden -s -Wl,-z,max-page-size=65536 -Wl,--build-id=none -Wl,-z,now -o thunar-hidden.so thunar-hidden.c
