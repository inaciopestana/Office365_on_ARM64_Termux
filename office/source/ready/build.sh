#!/bin/sh
# Builds ready.exe (ARM64) and ask.exe (x64, like the library that it loads) with llvm-mingw in the PATH
set -e
cd "$(dirname "$0")"
aarch64-w64-mingw32-clang -municode -mwindows -O2 -Wall -s -o ready.exe ready.c -ladvapi32 -luser32
x86_64-w64-mingw32-clang -municode -mwindows -O2 -Wall -s -o ask.exe ask.c
ls -l ready.exe ask.exe
