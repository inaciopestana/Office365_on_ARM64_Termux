#!/bin/sh
# Builds file-dialog for the computer where it runs. On an ARM64 Ubuntu: sudo apt install gcc pkg-config libgtk-3-dev libx11-dev
set -e
cc -O2 -Wall -Wextra -Wno-unused-parameter -Wno-missing-field-initializers -Wno-cast-function-type -s -Wl,-z,max-page-size=65536 -Wl,--build-id=none -Wl,-z,now -o file-dialog file-dialog.c \
  $(pkg-config --cflags --libs gtk+-3.0 gio-unix-2.0) -lX11
