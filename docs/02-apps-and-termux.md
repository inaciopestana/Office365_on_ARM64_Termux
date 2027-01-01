# 02 — Apps and Termux setup

## Required apps

| App | Purpose | Where to get it |
|---|---|---|
| **Termux** | shell; runs `start` and `su` | the Termux project's [GitHub releases](https://github.com/termux/termux-app/releases) (file ending in `arm64-v8a.apk`) or F-Droid (**not** the Play Store version). The `sharedUid` variant of Termux:X11 needs the one from **GitHub** |
| **Termux:X11** (APK, package `com.termux.x11`) | screen for the XFCE desktop | the author uses a **fork with a second monitor and without touchpad pinch-zoom**: see [02b](02b-termux-x11-no-pinch.md). The stock app also works, without these two: [termux/termux-x11](https://github.com/termux/termux-x11/releases/tag/nightly) (nightly) |
| **Root manager** | authorizing Termux's `su` | the one of your root. The author uses KernelSU for Samsung [`samsung-v2.2`](https://github.com/diabl0w/KernelSU/releases/tag/samsung-v2.2); see [step 0](01-temporary-root-dfroot.md) |
| *(optional)* Termux:API | only to try the microphone ([06](06-storage-and-audio.md)) | same source as Termux |

The X server used is **the one inside the Termux:X11 APK**: `ubuntu-chroot.sh` starts it as root through
`app_process` with `TMPDIR` pointing at the chroot's `/tmp`. The `termux-x11` Termux package is **not** needed.

## Termux packages

```sh
sh scripts/termux/bootstrap-termux.sh     # = pkg install curl tar busybox pulseaudio unzip
```

- `curl` and `tar`: download and extract the rootfs and Mesa.
- `busybox`: the script uses `busybox mount/chroot`; without it it falls back to `/system/bin/toybox` (**untested**).
- `pulseaudio`: chroot sound.
- `unzip`: opens the Mesa build kept in `mesa/`.

On devices with an Adreno GPU the installation also adds [Termux:VA](https://github.com/lfdevs/termux-va) 0.1.0 (`sh scripts/termux/install-termux-va.sh`), which decodes the video of
[scrcpy](14-scrcpy.md).

## Install the scripts

```sh
sh scripts/termux/install.sh          # no root, from the repository cloned in Termux
```

It **starts by** running `install-x11.sh`: it gets the Termux permissions it needs (install unknown apps, all files),
asks which **Termux:X11** you want — the official nightly or the author's build — and installs the APK.
Details in [02b](02b-termux-x11-no-pinch.md). Skip that step with `SKIP_X11=1 sh scripts/termux/install.sh`.

Installs `~/ubuntu-chroot.sh`, `$PREFIX/bin/start`, `$PREFIX/bin/chroot-audio` and `$PREFIX/bin/chroot-video` (with `.bak` copies of old ones).
It also copies `scripts/chroot/`, `config/xfce/` and `office/` to `~/tab-chroot-files`, which the `apps`, `keyboard`, `chrome-language`, `xfce-config` and
`office` commands need.

Alternative through `adb push` (uses root to copy from `/sdcard/Download`): `scripts/termux/install-via-adb.sh`. It installs only the three
commands, enough for Ubuntu and XFCE; for the commands listed above, clone the repository.

## Check

```sh
sh scripts/termux/device-info.sh
su -c "sh $HOME/ubuntu-chroot.sh check"     # uid, kernel, SELinux, /data, graphics, downloads
```

`check` must show `uid: 0`. The line `graphics:` says who will draw: `adreno` (the GPU) or `software` (the processor), see [05](05-gpu-mesa-kgsl.md#which-gpus). `install` requires at least **3 GB free** in `/data`, and
`office` another **10 GB**; plan for about 17 GB in all (about 12 GB stay in use).
