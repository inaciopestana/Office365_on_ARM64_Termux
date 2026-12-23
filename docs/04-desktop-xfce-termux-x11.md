# 04 — XFCE desktop with Termux:X11

## Usage

```sh
start                 # desktop (starts PulseAudio, Termux:X11 and XFCE)
WAKE=1 start          # keeps the Termux wake-lock while the desktop runs
start run apt update  # root in the chroot
start root            # root shell
start stop            # unmounts everything
```

To leave: log out of XFCE, or `Ctrl+C` in Termux. The mounts stay; `start stop` unmounts them.

## What `desktop` does on every run

1. Mounts the chroot (idempotent), rewrites `/usr/local/bin/start-desktop` (script changes take effect without reinstalling), cleans leftovers of the previous session.
2. Installs `x11-xkb-utils` and `gnome-themes-extra` if missing.
3. Starts the `sudo` bridge ([03](03-chroot-ubuntu-2604.md)).
4. Starts the Termux:X11 server as root and opens the app; opens XFCE as the chroot user.

## `start-desktop` defaults

- UI in **English** (`en_US.UTF-8`), **ABNT2** keyboard (`setxkbmap -model abnt2 -layout br`, reapplied by autostart), **Adwaita-dark** theme (applied once, then it is yours).
- **xfwm4 compositor OFF** (with Zink/Turnip on Termux:X11 it tends to give a white screen; apps still use the GPU). To turn it on: `touch ~/.comp`.
- `touch ~/.nogpu` → software rendering (llvmpipe), no KGSL.
- GPU: `MESA_LOADER_DRIVER_OVERRIDE=kgsl`, `TU_DEBUG=noconform`; Vulkan with `VK_LOADER_DRIVERS_DISABLE='*lvp*'` (hides llvmpipe so Wine/DXVK use Turnip).
- `perf`: the `performance` governor is **opt-in** (`touch /data/local/ubuntu/perf` or `start perf on`).
- Desktop output goes to `~/.desktop.log` **without** the harmless `glXGetMscRateOML` and `XFree86-VidModeExtension` warnings
  (Chrome/Electron dumped them endlessly into the Termux terminal).

## Tips (answered during development; **results not confirmed on the device**)

- **Centered windows** (xfwm4's default puts big windows in a corner):
  `xfconf-query -c xfwm4 -p /general/placement_mode -n -t string -s center` and
  `xfconf-query -c xfwm4 -p /general/placement_ratio -n -t int -s 100`; a known xfconf bug reverts this on boot
  (reapply through autostart). Apps that set their own position (Chrome) may ignore it.
- **Network volumes in Thunar:** `start run apt-get install -y gvfs gvfs-backends`; connect with `Ctrl+L` →
  `smb://server/share` or `sftp://...`. The network browse list is probably empty without `avahi`; `gvfs-fuse`
  does not work (there is no `/dev/fuse` in the chroot).
- **Camera:** practically not possible (it would need the `v4l2loopback` kernel module); use Android's own app/Chrome.
- **Logout:** the `can't open /proc/PID/cmdline` noise was fixed by reversing the order of the redirections.
