# 05 — GPU: which ones are accelerated, why a modified Mesa (Turnip/KGSL), and how it is installed

## Which GPUs

| GPU | Who draws | Mesa |
|---|---|---|
| **Adreno 6xx, 7xx, 8xx** | the GPU | the build of this repository, over Ubuntu's |
| **any other**: Mali, Immortalis, Xclipse, PowerVR, Adreno 5xx and older | the processor (software, `llvmpipe`) | Ubuntu's own |

`install` decides, from `/dev/kgsl-3d0` and `/sys/class/kgsl/kgsl-3d0/gpu_model`; `su -c "sh ~/ubuntu-chroot.sh check"` shows the choice without installing anything. The choice stays in that Ubuntu:
only an installation for Adreno has `/etc/profile.d/10-kgsl.sh`, and the desktop looks at it each time.

- **Tested here:** Adreno 740 on the author's tablet. On the same code, lfdevs' [list of confirmed models](https://github.com/lfdevs/mesa-for-android-container) has 660, 710, 720, 722, 730, 732, 735, 740,
  750, 810, 829, 830 and 840, with 825 and 850 as experimental. The others of these three families are in the driver, without a confirmation there.
- **Software:** Office, XFCE and Chrome do not need a GPU, only more of the processor. Word, Excel and PowerPoint opened that way on [clean ARM64 machines](../README.md#verification-status); how fast it
  feels on a phone or tablet was not measured.
- **To choose by hand:** `GRAPHICS=software` or `GRAPHICS=adreno` before the installation command. After installing for Adreno, `touch ~/.nogpu` in Ubuntu makes the processor draw from the next time
  the desktop is opened: useful to find out if a problem comes from the driver.

The rest of this page is about Adreno.

## Short version

- Ubuntu's own Mesa **cannot see this GPU**. On Android an Adreno is only reachable through **`/dev/kgsl-3d0`** (Qualcomm's
  KGSL driver); there is no `/dev/dri`, which is what a normal Linux Mesa looks for. Without a KGSL-capable Mesa everything
  falls back to `llvmpipe`, drawing on the CPU.
- KGSL support comes from [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container)
  (original KGSL work by Lucas Fryzek and xMeM). On the author's tablet that build gives OpenGL as `FD740` (freedreno) and Vulkan as `Turnip Adreno 740`.
- For Office this repository uses **that same source plus two small fixes**, because Word could freeze with a black window while
  the GPU sat idle. The exact build is in [`mesa/`](../mesa/README.md) and the two patches in [`mesa/patches/`](../mesa/patches/).

## Why Office is what exposes the problem

Word, Excel and PowerPoint draw every frame with Direct3D 11 and Direct2D. Inside Wine that work goes through these layers:

```text
Word (x64 / ARM64EC)
  └─ windows.ui, Direct2D, Direct3D 11     Wine/Soda
       └─ wined3d                          translates Direct3D to OpenGL, on its own thread
            └─ freedreno (FD740)           Mesa's OpenGL driver
                 └─ KGSL (/dev/kgsl-3d0)   Android kernel driver
                      └─ Adreno (740 on the author's tablet)
```

`wined3d` marks the end of each batch of drawing with an OpenGL *fence* and another thread, in another OpenGL context, waits for
it before reusing the memory. Office composes the page, the ribbon and each menu as separate layers, so these waits happen
for every layer of every frame. A driver that mishandles one of them once is enough to stop the whole window. A game or `glmark2`
normally uses a single context and never shows it.

What was measured during a freeze on the tablet:

| Observation | Meaning |
|---|---|
| Wine's drawing thread at ~99% of one CPU core, 73% of it in the kernel | something was spinning, not computing |
| GPU at **0%** (`/sys/class/kgsl/kgsl-3d0/gpu_busy_percentage`) | the GPU had nothing to do: the work never reached it |
| `fence not signaled after 10 seconds` in the log | the wait was for a fence that nobody had sent |

## What the two patches change

**1. [`0001-freedreno-kgsl-timestamp-wait-units.patch`](../mesa/patches/0001-freedreno-kgsl-timestamp-wait-units.patch) — a wait 1,000,000 times too long.**
freedreno passes timeouts in **nanoseconds**; the KGSL request (`IOCTL_KGSL_DEVICE_WAITTIMESTAMP_CTXTID`) expects **milliseconds**. The
value went through unconverted, so "wait at most 50 ms" became about 14 hours. The patch converts it, waits in slices of one second and
returns `-ETIMEDOUT` as the other freedreno back end does.

**2. [`0002-mesa-never-defer-glFenceSync-flush.patch`](../mesa/patches/0002-mesa-never-defer-glFenceSync-flush.patch) — a fence that only one thread could send.**
When a program has a single OpenGL context, Mesa creates the fence *deferred*: it is only sent to the GPU later. That is safe only while
nobody else can wait for it. `wined3d` creates more contexts that share with the first one **afterwards**, and one of them could wait
forever for a fence that only the first context can send. The patch always sends the fence immediately.

With `FD_KGSL_WAIT_DEBUG=1` this build also prints a line when a wait takes more than 5 seconds.

Source: branch [`fix/kgsl-wait-timeout`](https://github.com/inaciopestana/mesa-for-android-container/tree/fix/kgsl-wait-timeout) of the
author's fork, commit `8a631f8c9`, on top of lfdevs' `c49a0725` (2026-12-13). The file in `mesa/` is the artifact of that
branch's build of 2026-12-21, byte for byte (same SHA-256).

## What it does and does not solve — honestly

- The two defects are real and visible in the source, but **they were not the only cause of freezes**. Two others were in Wine: a lock
  order problem when several layers were drawn in parallel (fixed in the modified Soda) and dialogs hidden behind the window.
- A black window with the GPU at 0% was seen again on 2026-12-22, with version 2105 of Office and layers drawn in parallel. The log of that opening names
  the driver `git-406c855703`: a build **without** these two fixes, not this one. No freeze has been recorded with this build (`git-8a631f8c95`).
- The Office launcher still sets two variables from that time, and Office 365 (ARM64 hybrid, version 2108) has been stable with them:

| Variable | Effect | Cost |
|---|---|---|
| `GALLIUM_THREAD=0` | Mesa does not hand its work to a separate driver thread | none that could be measured with the Soda of 25 December 2026 ([09](09-soda.md#faster-since-soda-office365-r4)) |
| `WINE_UI_SERIAL=1` | Wine draws the window's layers one at a time | none with version 2108, which hardly uses those layers ([09](09-soda.md#two-copies-of-windowsuidll)) |

- Using lfdevs' newest release instead (`MESA=latest`) should work for the desktop, Chrome and games. With Office it brings the two
  defects back unless they have been fixed there in the meantime; this was not checked.
- `MESA_LOADER_DRIVER_OVERRIDE=zink` (OpenGL over Vulkan) also starts, but Word closed with it.

## How the script installs it

`scripts/termux/install-all.sh` uses the build in `mesa/`. Running `ubuntu-chroot.sh fetch` by hand, without `MESA_TARBALL`, downloads the newest lfdevs release instead:

1. `fetch` queries `releases?per_page=30` of the repository above and takes the **first** release that has the file
   `mesa-for-android-container_*_ubuntu_resolute_arm64.tar.gz`. **The version is not pinned:** it is the newest release
   *on the day of `fetch`* (builds named `X.Y.0-devel-YYYYMMDD`, synced with upstream). The GitHub SHA256 digest is checked.
2. `install` (phase `gpu-pre`) installs the Ubuntu packages (`libegl-mesa0 libgbm1 libgl1-mesa-dri libglx-mesa0
   mesa-libgallium mesa-vulkan-drivers libvulkan1 libegl1 vulkan-tools mesa-utils mesa-utils-bin`), **extracts the tarball over** the
   rootfs (`tar -xzp … --no-overwrite-dir`) and runs `ldconfig`.
3. Phase `gpu-post`: `apt-mark hold` on the first six of them (the ones the tarball replaces), so `apt upgrade` does **not** overwrite the KGSL Mesa.

Variables: `MESA_LOADER_DRIVER_OVERRIDE=kgsl` and `TU_DEBUG=noconform` (in `/etc/profile.d/10-kgsl.sh`, `/etc/environment` and `start-desktop`), and
`VK_LOADER_DRIVERS_DISABLE='*lvp*'` (in `/etc/profile.d/11-vulkan.sh` and `start-desktop`).

## What the driver says (measured on the author's tablet, 2026-12-23)

This was measured with the build that the tablet had before, `git-406c855703`, without the two fixes. The one of this repository is also 27.0.0-devel and says **`git-8a631f8c95`** (seen on the tablet on 2026-12-25, after
the installation from scratch). To see yours: `glxinfo -B | grep version`.

| Item | Value |
|---|---|
| Vulkan | `deviceName = Turnip Adreno (TM) 740`, `driverName = turnip Mesa driver`, `driverInfo = Mesa 27.0.0-devel (git-406c855703)`, `apiVersion 1.4.368`, `conformanceVersion 1.4.6.1`, `driverID = DRIVER_ID_MESA_TURNIP` |
| OpenGL | vendor `freedreno`, renderer `FD740`, `4.6 (Compatibility Profile) Mesa 27.0.0-devel (git-406c855703)`, 11185 MB reported video memory |
| EGL | `EGL driver name: kgsl` (plus `swrast` as the software fallback) |
| Kernel node | `/dev/kgsl-3d0` (`crw-rw-rw-`), `gpu_model` = `Adreno740v2`; there is **no** `/dev/dri` (expected: KGSL, not DRM) |
| Ubuntu packages (held with `apt-mark hold`) | `libegl-mesa0 libgbm1 libgl1-mesa-dri libglx-mesa0 mesa-libgallium mesa-vulkan-drivers` = `26.0.8-1ubuntu0.3`; `libvulkan1` / `vulkan-tools` = `1.4.341.0`; `mesa-utils` `9.0.0-2build1`. The `27.0.0-devel` libraries come from the **tarball extracted over** these packages |
| Tarball of this repository | `mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64` (`git-8a631f8c95`), kept in [`mesa/`](../mesa/README.md) with its SHA-256 |

Environment that is set in the desktop session (checked in the `xfce4-panel` process and in the terminal), from
`/etc/profile.d/10-kgsl.sh`, `/etc/profile.d/11-vulkan.sh`, `/etc/environment` and `start-desktop`:

```sh
MESA_LOADER_DRIVER_OVERRIDE=kgsl
TU_DEBUG=noconform
VK_LOADER_DRIVERS_DISABLE=*lvp*      # hides llvmpipe (CPU) from Vulkan so Wine/DXVK pick Turnip
# also exported in the session: GDK_BACKEND=x11  XDG_SESSION_TYPE=x11  DISPLAY=:0
```

Harmless messages seen with this setup: `MESA-LOADER: failed to retrieve device information` (no DRM node) and
`Call to 'vkEnumeratePhysicalDevices' in ICD …libvulkan_powervr_mesa.so failed` (an ICD for hardware that is not here).
The Vulkan ICD list contains the stock Mesa ICDs plus `freedreno_icd.aarch64.json` (the KGSL-capable Turnip).

To use exactly this build instead of "the newest release", see [`mesa/README.md`](../mesa/README.md)
(`MESA_TARBALL=… sh ~/ubuntu-chroot.sh fetch`).

## Check that the GPU is in use

```sh
vulkaninfo --summary | grep -i -E 'deviceName|driverName'    # expected: Turnip / Adreno and your model. llvmpipe = the processor
glxinfo -B | grep -i -E 'renderer|version'
```

## Updating Mesa (manual)

1. In Termux (no root): `rm -f ~/ubuntu-dl/mesa.tar.gz && sh ~/ubuntu-chroot.sh fetch` (downloads both again; the rootfs is checked again).
2. In the chroot (as root, `start run bash`): `apt-mark unhold <the packages>`, reinstall them from Ubuntu (`apt-get install --reinstall …`),
   extract the new tarball over it (`tar -xzp -C / -f …`), `ldconfig`, `apt-mark hold …`.
   *(Procedure derived from `install`; there is no `mesa-update` subcommand yet — to do.)*
