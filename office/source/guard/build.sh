#!/bin/sh
# Builds the guard version.dll and the simulation. Needs llvm-mingw in the PATH.
set -e
CC=x86_64-w64-mingw32-clang; C="-Os -ffreestanding -fno-stack-protector -Wall -c"; L="-nostdlib -s -Wl,--no-insert-timestamp"
$CC $C -o version.o version.c && $CC $L -shared -o version.dll version.o version.def -Wl,-e,DllMain -lkernel32
$CC -c -o fake.o fake.s && $CC $L -shared -o AppVIsvSubsystems64.dll fake.o -Wl,-e,entry
$CC $C -o test.o test.c && $CC $L -mconsole -o guard-test.exe test.o -Wl,-e,entry -lversion -lkernel32
