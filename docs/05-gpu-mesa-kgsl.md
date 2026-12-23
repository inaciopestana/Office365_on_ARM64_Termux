# 05 — GPU: Mesa Turnip/KGSL in the chroot

The Adreno 740 is accessed through **`/dev/kgsl-3d0`** (the Android driver), not DRM. Ubuntu does not ship a Mesa with
the KGSL backend; we use the one from [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container)
(original source of the KGSL patch: Lucas Fryzek/xMeM, maintained by lfdevs).

## How the script installs it

1. `fetch` queries `releases?per_page=30` of the repository above and takes the **first** release that has the file
   `mesa-for-android-container_*_ubuntu_resolute_arm64.tar.gz`. **The version is not pinned:** it is the newest release
   *on the day of `fetch`* (builds named `X.Y.0-devel-YYYYMMDD`, synced with upstream). The GitHub SHA256 digest is checked.
2. `install` (phase `gpu-pre`) installs the Ubuntu packages (`libegl-mesa0 libgbm1 libgl1-mesa-dri libglx-mesa0
   mesa-libgallium mesa-vulkan-drivers libvulkan1 libegl1 vulkan-tools mesa-utils`), **extracts the tarball over** the
   rootfs (`tar -xzp … --no-overwrite-dir`) and runs `ldconfig`.
3. Phase `gpu-post`: `apt-mark hold` on those packages, so `apt upgrade` does **not** overwrite the KGSL Mesa.

Variables (in `/etc/profile.d/10-kgsl.sh`, `/etc/environment` and `start-desktop`):
`MESA_LOADER_DRIVER_OVERRIDE=kgsl`, `TU_DEBUG=noconform`, `VK_LOADER_DRIVERS_DISABLE='*lvp*'`.

## Version in use (measured on the author's tablet, 2026-12-23)

| Item | Value |
|---|---|
| Vulkan | `deviceName = Turnip Adreno (TM) 740`, `driverName = turnip Mesa driver`, `driverInfo = Mesa 27.0.0-devel (git-406c855703)`, `apiVersion 1.4.368`, `conformanceVersion 1.4.6.1`, `driverID = DRIVER_ID_MESA_TURNIP` |
| OpenGL | vendor `freedreno`, renderer `FD740`, `4.6 (Compatibility Profile) Mesa 27.0.0-devel (git-406c855703)`, 11185 MB reported video memory |
| EGL | `EGL driver name: kgsl` (plus `swrast` as the software fallback) |
| Kernel node | `/dev/kgsl-3d0` (`crw-rw-rw-`), `gpu_model` = `Adreno740v2`; there is **no** `/dev/dri` (expected: KGSL, not DRM) |
| Ubuntu packages (held with `apt-mark hold`) | `libegl-mesa0 libgbm1 libgl1-mesa-dri libglx-mesa0 mesa-libgallium mesa-vulkan-drivers` = `26.0.8-1ubuntu0.3`; `libvulkan1` / `vulkan-tools` = `1.4.341.0`; `mesa-utils` `9.0.0-2build1`. The `27.0.0-devel` libraries come from the **tarball extracted over** these packages |
| Tarball used | `mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64` — kept in [`mesa/`](../mesa/README.md) with its SHA-256 |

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

The author says this Mesa build is the one that copes with a loop seen with Office/Wine — **the reason and any differences
from the upstream lfdevs release are documented in the Office/Wine part** (separate session). For Office the Mesa
version matters: a *fence*-related Word freeze was investigated with Mesa 27.0.0-devel (part 2). If the freeze
returns, one workaround is `GALLIUM_THREAD=0`.

To use exactly this build instead of "the newest release", see [`mesa/README.md`](../mesa/README.md)
(`MESA_TARBALL=… sh ~/ubuntu-chroot.sh fetch`).

## Check that the GPU is in use

```sh
vulkaninfo --summary | grep -i -E 'deviceName|driverName'    # expected: Turnip / Adreno 740
glxinfo -B | grep -i -E 'renderer|version'
```

## Updating Mesa (manual)

1. In Termux (no root): `rm ~/ubuntu-dl/mesa.tar.gz && sh ~/ubuntu-chroot.sh fetch` (downloads both again; the rootfs is checked again).
2. In the chroot (as root, `start run bash`): `apt-mark unhold <the packages>`, reinstall them from Ubuntu (`apt-get install --reinstall …`),
   extract the new tarball over it (`tar -xzp -C / -f …`), `ldconfig`, `apt-mark hold …`.
   *(Procedure derived from `install`; there is no `mesa-update` subcommand yet — to do.)*
