# 03 — Ubuntu 26.04 chroot (`scripts/ubuntu-chroot.sh`)

Everything is done by **a single POSIX `sh` script** that runs as root (`su -c "sh ~/ubuntu-chroot.sh <command>"`).
The Termux `start` command is just a shortcut to it (see [04](04-desktop-xfce-termux-x11.md)).

## Commands

| Command | Root? | What it does |
|---|---|---|
| `fetch` | **no** (plain Termux) | Downloads the `ubuntu-base 26.04 arm64` rootfs (checks the official SHA256) and the KGSL Mesa (checks the GitHub digest). Goes to `~/ubuntu-dl/` |
| `check` | yes | uid, kernel, SELinux, busybox, `/data`, which driver will draw (`adreno` or `software`), whether downloads exist |
| `install [user]` | yes | Extracts to `/data/local/ubuntu/rootfs`, sets up network/hostname/locale/timezone, creates your user (asks for the name if you do not give one), installs base + Mesa. With an Adreno 6xx, 7xx or 8xx it puts the Mesa with KGSL on top and **holds** the Mesa packages ([05](05-gpu-mesa-kgsl.md#which-gpus)) |
| `desktop-install` | yes | Installs XFCE and utilities; at the end it offers the apps menu |
| `desktop` | yes | Starts Termux:X11 as root and XFCE as the chroot user (this is what `start` does) |
| `start [user\|root]` | yes | Shell in the chroot, as your user or the one given. From Termux: **`start start`** (`start` alone opens the desktop) |
| `run <cmd>` / `root` | yes | Command/shell **as root** of the chroot |
| `stop` | yes | Kills chroot processes and unmounts everything |
| `status` | yes | Shows the mounts and SELinux |
| `perf on\|off\|status` | yes | CPU `performance` governor (sysfs only; reverts on reboot). Opt-in |
| `apps` | yes | Menu of optional apps: Chrome, Claude, Thunar… ([04](04-desktop-xfce-termux-x11.md)) |
| `keyboard` / `chrome-language` | yes | Keyboard layout ([04](04-desktop-xfce-termux-x11.md)) / Chrome's language ([07](07-chrome-and-claude.md)) |
| `xfce-config` | yes | Applies the author's XFCE layout ([04](04-desktop-xfce-termux-x11.md)) |
| `integration` | yes | Sound for ALSA programs ([06](06-storage-and-audio.md)), the dark preference for programs that follow the system, wallpaper, panel and room for maximized windows on the second monitor ([02b](02b-termux-x11-no-pinch.md#wallpaper-panel-and-icons-there)), whole icons in the title bars and Windows' own files hidden in Thunar ([04](04-desktop-xfce-termux-x11.md)), the `wine` command ([09](09-soda.md#other-windows-programs-the-wine-command)). Part of `desktop-install` |
| `refresh` | yes | Gives the installed commands (`inkscape`, `scrcpy`, `samsung-dex`, `wine`, `tab-theme`…) the version of this repository; the installation command does it at each update |
| `x11-prefs` | yes | Applies the recommended Termux:X11 settings ([02b](02b-termux-x11-no-pinch.md)) |
| `office` | yes | Installs the dependencies of Office and prepares its installation in the desktop ([10](10-install-office.md)) |
| `purge` | yes | Deletes the rootfs (refuses if anything is mounted; asks for "YES") |

Useful variables: `BIND_SDCARD=0`, `BIND_EXTSD=0`, `SDCARD_SRC=/path` (see [06](06-storage-and-audio.md)); `X11_BIND_TERMUX=1` (rare).

## Step-by-step installation

```sh
# Termux, no root
sh ~/ubuntu-chroot.sh fetch

# with root active
su -c "sh $HOME/ubuntu-chroot.sh check"
su -c "sh $HOME/ubuntu-chroot.sh install"          # asks for the user name; takes a while; then asks for its password
su -c "sh $HOME/ubuntu-chroot.sh desktop-install"  # XFCE
```

The user name can also be given directly: `install maria` (with `install-all.sh`: `UBUNTU_USER=maria sh scripts/termux/install-all.sh`). Lowercase letters, digits, `_` and
`-`; names that Ubuntu already uses are refused. It is stored in `/data/local/ubuntu/user`.

The terminal shows the model of the device: **`maria@TabS9`** on the author's, `maria@Pixel-9-Pro` on a Pixel 9 Pro. Inside a chroot the machine name is always Android's (`localhost`), so the script writes the name in the prompt of
`/etc/skel/.bashrc`, `/etc/bash.bashrc` and root's `.bashrc`. For another name: `su -c "TAB_NAME=MyTab sh $HOME/ubuntu-chroot.sh install"`. An Ubuntu installed
with an earlier version receives it once, the next time `start` opens the desktop.

*Built-in Brazilian defaults* (change them in the script if needed): locales `en_US.UTF-8` and `pt_BR.UTF-8` (system
default `pt_BR`; the desktop UI starts in English), ABNT2 keyboard (the installation asks), time zone `America/Sao_Paulo` only if Android does not give its own, DNS `1.1.1.1`/`8.8.8.8`.

## Safety decisions (why it is this way)

- Everything lives in `/data/local/ubuntu` (an ordinary directory of `/data`); `guard_path` refuses any other place.
- **No remounts** of `/`, `/system`, `/vendor`, `/product` or `/data`. The only remount is of the rootfs' own *bind*, to allow `suid` just there.
- The chroot's `/dev` is a **minimal tmpfs**: `null zero full random urandom tty`, `kgsl-3d0`/`kgsl`/`ion`, `dma_heap`,
  `pts`, `shm`, and `fuse` when the [OneDrive folder](13-onedrive.md) is used. **There is no `/dev/block`**: inside the chroot you cannot `dd`/`mkfs` the partitions.
- `/sys` is mounted **read-only**; `/proc` with `nosuid,nodev,noexec`.
- `purge` refuses to delete while anything is mounted (deleting with the real `/dev` mounted would be dangerous).
- On reboot everything unmounts by itself; the rootfs stays in `/data`.
- If the X server fails to start with SELinux *Enforcing*, `desktop` tries `setenforce 0` (until reboot), as the
  Termux:X11 README asks for chroot. This is a temporary reduction in security; be aware of it.

## `sudo` does not work (Samsung DEFEX) — the "bridge"

Samsung's DEFEX kills processes that try to become root through *setuid* inside the chroot (the real `sudo` prints "Killed"). The bridge is used on every device, also where the real `sudo` would work.
Solution: with the desktop open, a small daemon **outside the chroot** serves requests from the **desktop user** over a
FIFO and runs the command as root **inside the chroot** (not as Android root). The user's `sudo` becomes that client
(`/usr/local/lib/rootbridge-sudo`, registered in *alternatives*; the real `sudo` binaries lose their *setuid* bit).
Without the desktop open, use `start run <command>`.

## Installed by default

- Base packages: `sudo nano locales tzdata ca-certificates curl wget less iproute2 iputils-ping procps psmisc xz-utils zstd`.
- `/etc/apt/apt.conf.d/01android`: `APT::Sandbox::User "root"` (the `_apt` user has no network on Android).
- A `policy-rc.d` that prevents services from starting (there is no systemd).
- Android groups: `aid_inet` (3003), `aid_net_raw` (3004), `aid_graphics` (1003); the user joins them (and `sudo video render`).
