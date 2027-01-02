# Sources of the files in `office/data`

## `version.dll` (crash guard)

`guard/version.c` and `version.def` build the DLL; `fake.s` and `test.c` build the simulation (`AppVIsvSubsystems64.dll` here is a **fake of ours**,
a few bytes that reproduce the failing sequence, not Microsoft's file). With [llvm-mingw](https://github.com/mstorsjo/llvm-mingw) in the `PATH`:

```sh
cd guard && sh build.sh
```

It writes `version.dll`, `AppVIsvSubsystems64.dll` and `guard-test.exe`. The committed files were built with llvm-mingw 20250709 (UCRT).

## `ready.exe` and `ask.exe` (keep Wine and the service of Office waiting)

`ready/ready.c` starts the desktop of Wine, COM and the Click-to-Run service, and stays there without a window; [docs/11](../../docs/11-office-internals.md#wine-waiting-for-the-next-app) says why.
`ready/ask.c` runs once after it: it loads `AppvIsvSubsystems64.dll` from the installed Office, as the apps do, so that the service of Office is ready for the first one.
With llvm-mingw in the `PATH`:

```sh
cd ready && sh build.sh
```

The committed files (`ready.exe` for ARM64, `ask.exe` for x64) were built with llvm-mingw 20250709 (UCRT).

## `names.so` (an address of Microsoft that answers)

`names/names.c` replaces `getaddrinfo()` for one name, only in the Office processes; [docs/11](../../docs/11-office-internals.md#the-first-opening) says why. On an ARM64 Ubuntu with
`gcc`, or elsewhere with `gcc-aarch64-linux-gnu`:

```sh
cd names && sh build.sh
```

The committed file was built with gcc 13.3 (Ubuntu 24.04, cross-compiled) and needs glibc 2.38 or newer.

## `file-dialog` (the window that opens and saves files)

`file-dialog/file-dialog.c` is the file window of Ubuntu for Windows programs; [docs/11](../../docs/11-office-internals.md#the-window-that-opens-and-saves-files) explains it. On an ARM64 Ubuntu, after
`sudo apt install gcc pkg-config libgtk-3-dev libx11-dev`:

```sh
cd file-dialog && sh build.sh
```

The committed file was built on ARM64 Ubuntu 26.04 and needs glibc 2.38 or newer. It works with a Soda that has the patch
[`comdlg32-file-dialogs-of-the-desktop`](../patches/comdlg32-file-dialogs-of-the-desktop.mypatch); others ignore it.

## `office-symbols-arm64.ttf` (check mark of the AutoSave button)

`symbols/make-font.py DejaVuSans.ttf output.ttf` (needs `fonttools`): a subset of DejaVu Sans with U+E10B drawn by us. The licence of
DejaVu/Bitstream Vera, which allows this under another name, is in [`symbols/LICENSE-DejaVu.txt`](symbols/LICENSE-DejaVu.txt).
