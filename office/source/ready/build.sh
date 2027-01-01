#!/bin/sh
# Builds ready.exe (ARM64) with llvm-mingw in the PATH
set -e
cd "$(dirname "$0")"
aarch64-w64-mingw32-clang -municode -mwindows -O2 -Wall -s -o ready.exe ready.c -ladvapi32 -luser32
ls -l ready.exe
