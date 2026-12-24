#!/bin/sh
# Compila a version.dll de protecao e a simulacao. Precisa do llvm-mingw no PATH.
set -e
CC=x86_64-w64-mingw32-clang; C="-Os -ffreestanding -fno-stack-protector -Wall -c"; L="-nostdlib -s -Wl,--no-insert-timestamp"
$CC $C -o version.o version.c && $CC $L -shared -o version.dll version.o version.def -Wl,-e,DllMain -lkernel32
$CC -c -o falso.o falso.s && $CC $L -shared -o AppVIsvSubsystems64.dll falso.o -Wl,-e,entra
$CC $C -o teste.o teste.c && $CC $L -mconsole -o teste2108.exe teste.o -Wl,-e,entrada -lversion -lkernel32
