# Office 365 on ARM64 via Termux — Galaxy Tab S9 (SM-X710)

This repository records, step by step and with scripts, how to run **Ubuntu 26.04 arm64 in a chroot** on the
**Galaxy Tab S9 Wi-Fi (SM-X710)**, with an XFCE desktop (Termux:X11) and an **accelerated Adreno GPU**
(Mesa Turnip/KGSL), without unlocking the bootloader. The end goal is to run **Microsoft 365
(Word/Excel/PowerPoint)** inside it with Wine/Soda (ARM64EC + FEX).

| Part | Content | Status |
|---|---|---|
| **1** | Temporary root → Termux → Ubuntu 26.04 chroot → XFCE → GPU → Chrome/Claude | documented here (see *Verification status*) |
| **2** | Modified Soda (Wine) + Office 365 | **in preparation** (to be added in a later session; see [docs/09](docs/09-soda-office.md)) |

> **Warning.** This relies on a kernel flaw (a *temporary* root) and a `chroot` with access to `/dev/kgsl-3d0`.
> Nothing here touches system partitions, but **you take the risk** for your own device. Root disappears on every
> reboot. The scripts were written for this tablet and firmware; on any other device, review everything before running it.

---

## Step 0 — everything starts with DFRoot (temporary root)

Without root there is no `chroot` and no GPU access. The tablet has a **locked bootloader** (the *OEM unlock* option
is not available), so the route is a **temporary root**: a kernel exploit that loads KernelSU in memory.
The tool used is **[DFRoot](https://github.com/diabl0w/DFRoot)**
(see [docs/01-temporary-root-dfroot.md](docs/01-temporary-root-dfroot.md)). Root lasts **until the next reboot**;
afterwards you simply repeat the procedure.

## Reference device (measured on the author's tablet)

| Item | Value |
|---|---|
| Model | Galaxy Tab S9 Wi-Fi, `SM-X710` (Snapdragon 8 Gen 2, Adreno 740) |
| Build (`ro.build.display.id`) | `BP4A.251205.006.X710XXS6EZF1` |
| Firmware / bootloader | `X710XXS6EZF1` (the `S6` is bootloader **binary 6**) |
| Android / One UI | Android 16 (SDK 36), One UI 8.5 |
| Security patch | 2026-06-05 |
| CSC | `ZTO` |
| **Kernel** | `5.15.189-android13-8-33413632-abX710XXS6EZF1` — `#1 SMP PREEMPT Thu Jun 18 02:34:07 UTC 2026` |
| Architecture | `aarch64`, **4 KB** pages, with `paca pacg` (no `fpac`) and `i8mm`, `bf16`, `bti` |

More details, and how to collect yours: [docs/DEVICE.md](docs/DEVICE.md).
**Do not update the firmware** (turn off automatic updates): temporary root depends on the exact build.

## Quick start

```sh
# --- Termux (no root) ---
pkg update -y && pkg install -y git
git clone https://github.com/inaciopestana/Office365_on_ARM64_Termux
cd Office365_on_ARM64_Termux
sh scripts/termux/bootstrap-termux.sh        # curl, tar, busybox, pulseaudio
sh scripts/termux/instalar.sh                # asks which Termux:X11 (official or no-pinch) and installs it, then installs
                                             # ~/ubuntu-chroot.sh, start and chroot-audio
sh scripts/termux/info-dispositivo.sh        # check build/kernel
sh ~/ubuntu-chroot.sh fetch                  # downloads the Ubuntu 26.04 rootfs and KGSL Mesa (sha256 checked)

# --- with temporary root active and Termux authorized in KernelSU ---
su -c "sh $HOME/ubuntu-chroot.sh check"
su -c "sh $HOME/ubuntu-chroot.sh install"            # extracts, installs base + Mesa; asks for the 'tab' user's password
su -c "sh $HOME/ubuntu-chroot.sh desktop-install"    # XFCE (takes a while); offers the apps menu at the end
su -c "sh $HOME/ubuntu-chroot.sh apps"               # optional apps menu (default: install all), see docs/04
su -c "sh $HOME/ubuntu-chroot.sh xfce-config"        # optional: the author's XFCE layout (panel, Docklike, 150% scaling)
su -c "sh $HOME/ubuntu-chroot.sh x11-prefs"          # only if your Termux:X11 is not the "-defaults" build (see docs/02b)

# --- daily use ---
start                # opens the XFCE desktop in Termux:X11
start run apt update # command as root inside the chroot
start stop           # unmounts everything (do this before removing the SD card)
```

> The script file names and their messages are still in Portuguese (`instalar.sh`, `info-dispositivo.sh`, …); the
> documentation is in English.

> **Termux:X11 app:** `instalar.sh` asks whether you want the **official nightly** or the author's fork build that
> disables touchpad pinch-zoom (the author uses the fork), grants Termux the permissions it needs and installs the APK —
> see [docs/02b](docs/02b-termux-x11-no-pinch.md). **Termux:X11 must be configured as shown there** (keyboard, pointer,
> fullscreen); the fork's `-defaults` APK already starts that way, and `x11-prefs` sets it on any other build.

> **Defaults of the chroot desktop:** keyboard **pt_BR ABNT2** (other layouts selectable: `su -c "sh ~/ubuntu-chroot.sh teclado"`),
> Chrome interface language **pt-BR** (selectable: `chrome-idioma`), UI language English. See [docs/04](docs/04-desktop-xfce-termux-x11.md)
> and [docs/07](docs/07-chrome-and-claude.md).

Details: [03 – chroot](docs/03-chroot-ubuntu-2604.md) · [04 – desktop](docs/04-desktop-xfce-termux-x11.md) ·
[05 – GPU/Mesa](docs/05-gpu-mesa-kgsl.md).

## Repository map

| Path | What it is |
|---|---|
| [`docs/DEVICE.md`](docs/DEVICE.md) | Reference device (build, kernel) and how to collect yours |
| [`docs/01-temporary-root-dfroot.md`](docs/01-temporary-root-dfroot.md) | Step 0: temporary root |
| [`docs/02-apps-and-termux.md`](docs/02-apps-and-termux.md) | Termux, Termux:X11, KernelSU and how to prepare them |
| [`docs/02b-termux-x11-no-pinch.md`](docs/02b-termux-x11-no-pinch.md) | Termux:X11 fork that stops the touchpad pinch-zooming the screen (build, patch, install; APKs in `apk/`) |
| [`docs/03-chroot-ubuntu-2604.md`](docs/03-chroot-ubuntu-2604.md) | How the chroot is built, with the safety decisions |
| [`docs/04-desktop-xfce-termux-x11.md`](docs/04-desktop-xfce-termux-x11.md) | XFCE, keyboard, theme, the sudo "bridge", tweaks |
| [`docs/05-gpu-mesa-kgsl.md`](docs/05-gpu-mesa-kgsl.md) | Mesa/Turnip over KGSL (version, how to check, how to update) |
| [`docs/06-storage-and-audio.md`](docs/06-storage-and-audio.md) | Internal/SD storage in the chroot and PulseAudio |
| [`docs/07-chrome-and-claude.md`](docs/07-chrome-and-claude.md) | Chrome (exact command) and Claude in the chroot — **partly open** |
| [`docs/08-keyring.md`](docs/08-keyring.md) | Keyring (gnome-keyring) — **partly open** |
| [`docs/09-soda-office.md`](docs/09-soda-office.md) | Soda + Office 365 — **to be documented in a later session** |
| [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) | Common messages and what to do |
| [`apk/`](apk/) | Termux:X11 no-touchpad-pinch APKs (universal = the one in use, and sharedUid; older build + newer `-defaults` build with the author's settings preset) with SHA-256 |
| [`patches/`](patches/) | `termux-x11-no-touchpad-pinch.patch` (the touchpad change, applies on upstream `dc56088`) and `termux-x11-defaults-author-settings.patch` (11 preference defaults) |
| [`mesa/`](mesa/) | The exact Mesa 27.0.0-devel (Turnip/KGSL) build the author runs, with SHA-256 and how to use it (`MESA_TARBALL`) |
| [`config/xfce/`](config/xfce/) | The author's XFCE configuration (panel, Docklike, clock, 150% DPI, xfwm4, Thunar): his original xfconf XML files |
| [`docs/img/`](docs/img/) | Screenshots (Termux:X11 settings, XFCE shortcut dialog) |
| [`scripts/ubuntu-chroot.sh`](scripts/ubuntu-chroot.sh) | Chroot manager (runs as root via `su`) |
| [`scripts/termux/`](scripts/termux/) | `start`, `chroot-audio`, installers (`instalar.sh`, `instalar-x11.sh`), `bootstrap-termux.sh`, `info-dispositivo.sh` |
| [`scripts/chroot/`](scripts/chroot/) | Run **inside** the chroot: `tab-apps` (apps menu, keyboard, Chrome language, XFCE config), `tab-sessao-init` (first-session shortcut), `chrome-certo`, `info-gpu.sh` |

## Verification status

- **Measured on the author's device:** the device table above. The chroot, the XFCE desktop with GPU, the sudo
  "bridge" and storage/audio were used day to day by the author throughout development.
- **Verified by simulation only** (while writing this documentation): syntax of every script (`sh -n`/`bash -n`),
  the non-root installer, and the `start` command with a fake `su`. The final versions of the patches (storage,
  warning filter, logout fix) were tested with mocks; **they were not redone on a clean tablet**.
- **Also simulated only (stubbed `apt`/`dpkg`/`curl`/`gpg`, a fake `/data/data/com.termux.x11`):** the apps menu
  (all/selected/idempotent/error cases), keyboard and Chrome-language choices, the XFCE config applier, the one-time
  Shift+Super+S shortcut, and `x11-prefs`. **Never run on the tablet:** the real Chrome `.deb` and Claude apt repository
  installs, the `--lang` flag, Claude's `--no-sandbox` launcher, and the xfconf XML applier on a real XFCE (the XML files themselves are the author's originals).
- **Not tested:** installation from scratch by someone else, other models/firmwares, microphone (`module-sles-source`).
- **Open items:** marked in docs 02b, 07, 08 and 09.

## Sources and credits

- Mesa with KGSL for containers: [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container).
- Termux:X11: [termux/termux-x11](https://github.com/termux/termux-x11).
- Temporary root: [DFRoot](https://github.com/diabl0w/DFRoot); a related tool is [Root My Galaxy](https://github.com/BuSung-dev/Root-My-Galaxy);
  third-party list: [awesome-temporary-root](https://github.com/fynks/awesome-temporary-root).
- Wine/Soda: [bottlesdevs/wine](https://github.com/bottlesdevs/wine) (part 2).

License: not yet defined by the author.
