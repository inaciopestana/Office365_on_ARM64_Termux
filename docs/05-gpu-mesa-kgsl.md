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

## Version in use

The author currently uses **Mesa 27.0.0-devel** (reported by him; the tarball comes from the same project, with or
without its own fixes). The exact version/commit is **not recorded here**:

> ✏️ *To fill in (in another session, or by running the command):*
> ```sh
> bash scripts/chroot/info-gpu.sh | tee ~/info-gpu.txt     # inside the chroot, in XFCE
> ```
> Record here: Mesa version, Turnip's `driverName`/`driverInfo`, and which lfdevs *release* it came from.

For Office the Mesa version matters: a *fence*-related Word freeze was investigated with Mesa 27.0.0-devel
(part 2). If the freeze returns, one workaround is `GALLIUM_THREAD=0`.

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
