# Office 365 on ARM64 via Termux — Galaxy Tab S9 (SM-X710)

Word, Excel and PowerPoint (Microsoft 365, version 2108) running **natively on Ubuntu 26.04 ARM64**, inside a chroot on a **Galaxy Tab S9 Wi-Fi
(SM-X710)**, without unlocking the bootloader: XFCE desktop on Termux:X11, **accelerated Adreno GPU**, a personal Microsoft account, OneDrive
folders and saving to OneDrive. No virtual machine: a modified Soda (Wine 11 + FEX, ARM64EC) runs the Windows programs.

This repository has the scripts and the step-by-step guides to repeat it.

| Part | Content | Guides |
|---|---|---|
| **1** | Temporary root → Termux → Ubuntu 26.04 chroot → XFCE → GPU → Chrome/Claude | [01](docs/01-temporary-root-dfroot.md)–[08](docs/08-keyring.md) |
| **2** | Modified Soda (Wine) → Office 2108 → Microsoft account → OneDrive | [09](docs/09-soda.md)–[11](docs/11-office-internals.md) |

What was really tested, and what was not, is in [Verification status](#verification-status).

> **Warning.** This relies on a kernel flaw (a *temporary* root) and a `chroot` with access to `/dev/kgsl-3d0`.
> Nothing here touches system partitions, but **you take the risk** for your own device. Root disappears on every
> reboot. The scripts were written for this tablet and firmware; on any other device, review everything before running it.

---

## Step 0 — everything starts with DFRoot (temporary root)

Without root there is no `chroot` and no GPU access. The tablet has a **locked bootloader** (the *OEM unlock* option
is not available), so the route is a **temporary root**: a kernel exploit that loads KernelSU in memory.
The tool used is **[DFRoot v4.7](https://github.com/diabl0w/DFRoot/releases/tag/v4.7)**, with KernelSU for Samsung `samsung-v2.2`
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

### Everything, in one command

With temporary root active and Termux authorized in KernelSU ([docs/01](docs/01-temporary-root-dfroot.md)), in Termux **without** `su`:

```sh
# 1. updates Termux and downloads this repository (each step runs only if the previous one worked)
ln -sfn "$PREFIX/etc/termux/mirrors/default" "$PREFIX/etc/termux/chosen_mirrors" &&
pkg --check-mirror upgrade -y -o Dpkg::Options::=--force-confold &&
pkg install -y git &&
git clone https://github.com/inaciopestana/Office365_on_ARM64_Termux &&
cd Office365_on_ARM64_Termux
```

The first line selects Termux's main mirror: otherwise `pkg` draws one at random, and some refuse the connection (`429 Too Many Requests`). The second updates
everything: on a fresh Termux, a new `git` does not open with the old libraries (`CANNOT LINK EXECUTABLE`).

```sh
# 2. Ubuntu → XFCE → apps → Office dependencies; first asks the user name you want in Ubuntu, later its password and a few other questions
sh scripts/termux/install-all.sh
```

```sh
# 3. opens the desktop; a terminal asks whether you accept Microsoft's terms, installs Soda and Office, then Chrome asks for your account
start
```

You need about **20 GB free** and a Microsoft 365 subscription of your own. Most of the time goes into downloads (Office alone is about 3 GB). If a stage fails, run the
same script again: it continues from there. Office in another language: `OFFICE_LANG=en-US sh scripts/termux/install-all.sh`.
The terminal of the desktop shows `your-name@TabS9`.

### The same, stage by stage

```sh
# --- Termux (no root), inside the cloned folder ---
sh scripts/termux/bootstrap-termux.sh        # curl, tar, busybox, pulseaudio, unzip
sh scripts/termux/install.sh                 # asks which Termux:X11 (official or no-pinch), installs it and
                                             # ~/ubuntu-chroot.sh, start and chroot-audio
sh scripts/termux/device-info.sh             # check build/kernel
sh ~/ubuntu-chroot.sh fetch                  # Ubuntu 26.04 rootfs and KGSL Mesa (for the Mesa used with Office, see mesa/README.md)

# --- with temporary root active and Termux authorized in KernelSU ---
su -c "sh $HOME/ubuntu-chroot.sh check"
su -c "sh $HOME/ubuntu-chroot.sh install"            # extracts, installs base + Mesa; asks for your user name and password
su -c "sh $HOME/ubuntu-chroot.sh desktop-install"    # XFCE (takes a while); offers the apps menu at the end
su -c "sh $HOME/ubuntu-chroot.sh apps"               # optional apps menu (default: install all), see docs/04. Office needs Chrome
su -c "sh $HOME/ubuntu-chroot.sh office"             # dependencies of Office; the rest runs in the desktop (docs/10)
su -c "sh $HOME/ubuntu-chroot.sh xfce-config"        # optional: the author's XFCE layout (panel, Docklike, 150% scaling)
su -c "sh $HOME/ubuntu-chroot.sh x11-prefs"          # only if your Termux:X11 is not the "-defaults" build (see docs/02b)

# --- daily use ---
start                # opens the XFCE desktop in Termux:X11
start run apt update # command as root inside the chroot
start stop           # unmounts everything (do this before removing the SD card)
```

**Already have Ubuntu 26.04 ARM64 with a desktop, on another device?** Part 2 also works alone: `sudo bash office/dependencies.sh`, then
`python3 office/office365.py install` in a terminal of the desktop. Chrome for ARM64 must be installed. Other devices were not tested.

> **Installed with an earlier version?** Until 24 December 2026 the scripts were in Portuguese; file names, commands and options changed. `git pull` and
> run `sh scripts/termux/install-all.sh` again: finished stages are skipped, nothing is reinstalled, and your settings are kept.

> **Termux:X11 app:** `install.sh` asks whether you want the **official nightly** or the author's fork build that
> disables touchpad pinch-zoom (the author uses the fork), grants Termux the permissions it needs and installs the APK —
> see [docs/02b](docs/02b-termux-x11-no-pinch.md). **Termux:X11 must be configured as shown there** (keyboard, pointer,
> fullscreen); the fork's `-defaults` APK already starts that way, and `x11-prefs` sets it on any other build.

> **Defaults of the chroot desktop:** keyboard **pt_BR ABNT2** (other layouts selectable: `su -c "sh ~/ubuntu-chroot.sh keyboard"`),
> Chrome interface language **pt-BR** (selectable: `chrome-language`), UI language English. See [docs/04](docs/04-desktop-xfce-termux-x11.md)
> and [docs/07](docs/07-chrome-and-claude.md).

Details: [03 – chroot](docs/03-chroot-ubuntu-2604.md) · [04 – desktop](docs/04-desktop-xfce-termux-x11.md) ·
[05 – GPU/Mesa](docs/05-gpu-mesa-kgsl.md) · [09 – Soda](docs/09-soda.md) · [10 – Office](docs/10-install-office.md) ·
[11 – how the Office part works](docs/11-office-internals.md).

## Repository map

| Path | What it is |
|---|---|
| [`docs/DEVICE.md`](docs/DEVICE.md) | Reference device (build, kernel) and how to collect yours |
| [`docs/01-temporary-root-dfroot.md`](docs/01-temporary-root-dfroot.md) | Step 0: temporary root |
| [`docs/02-apps-and-termux.md`](docs/02-apps-and-termux.md) | Termux, Termux:X11, KernelSU and how to prepare them |
| [`docs/02b-termux-x11-no-pinch.md`](docs/02b-termux-x11-no-pinch.md) | Termux:X11 fork that stops the touchpad pinch-zooming the screen (build, patch, install; APKs in `apk/`) |
| [`docs/03-chroot-ubuntu-2604.md`](docs/03-chroot-ubuntu-2604.md) | How the chroot is built, with the safety decisions |
| [`docs/04-desktop-xfce-termux-x11.md`](docs/04-desktop-xfce-termux-x11.md) | XFCE, keyboard, theme, the sudo "bridge", tweaks |
| [`docs/05-gpu-mesa-kgsl.md`](docs/05-gpu-mesa-kgsl.md) | **Why a modified Mesa** (FD740/KGSL), version, how to check, how to update |
| [`docs/06-storage-and-audio.md`](docs/06-storage-and-audio.md) | Internal/SD storage in the chroot and PulseAudio |
| [`docs/07-chrome-and-claude.md`](docs/07-chrome-and-claude.md) | Chrome (exact command) and Claude in the chroot |
| [`docs/08-keyring.md`](docs/08-keyring.md) | Keyring (gnome-keyring): how it is set up, with or without a password |
| [`docs/09-soda.md`](docs/09-soda.md) | The modified Soda (Wine + FEX): what was fixed, download, how to build |
| [`docs/10-install-office.md`](docs/10-install-office.md) | Installing and using Word, Excel and PowerPoint |
| [`docs/11-office-internals.md`](docs/11-office-internals.md) | How the launcher, the sign-in and each adjustment work |
| [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) | Common messages and what to do |
| [`apk/`](apk/) | Termux:X11 no-touchpad-pinch APKs (universal = the one in use, and sharedUid; older build + newer `-defaults` build with the author's settings preset) with SHA-256 |
| [`patches/`](patches/) | `termux-x11-no-touchpad-pinch.patch` (the touchpad change, applies on upstream `dc56088`) and `termux-x11-defaults-author-settings.patch` (11 preference defaults) |
| [`mesa/`](mesa/) | The exact Mesa 27.0.0-devel (Turnip/KGSL) build the author runs, its two patches, SHA-256 and how to use it (`MESA_TARBALL`) |
| [`office/`](office/) | Office installer and launcher, sign-in bridge (from Bottles), crash guard, symbol font, Wine patches |
| [`config/xfce/`](config/xfce/) | The author's XFCE configuration (panel, Docklike, clock, 150% DPI, xfwm4, Thunar): his original xfconf XML files |
| [`docs/img/`](docs/img/) | Screenshots (Termux:X11 settings, XFCE shortcut dialog) |
| [`scripts/ubuntu-chroot.sh`](scripts/ubuntu-chroot.sh) | Chroot manager (runs as root via `su`) |
| [`scripts/termux/`](scripts/termux/) | `start`, `chroot-audio`, installers (`install-all.sh` = everything, `install.sh`, `install-x11.sh`, `install-via-adb.sh`), `bootstrap-termux.sh`, `device-info.sh` |
| [`scripts/chroot/`](scripts/chroot/) | Run **inside** the chroot: `tab-apps` (apps menu, keyboard, Chrome language, XFCE config), `tab-session-init` (first-session shortcut), `chrome-launch`, `gpu-info.sh` |
| [`.github/`](.github/) | `office-rehearsal`: installs Office from scratch on a clean Ubuntu 26.04 ARM64 machine and opens the three apps |
| [`LICENSE`](LICENSE) | GPL-3.0 ([exceptions](#licences)) |

## Verification status

**Used on the author's tablet** (Galaxy Tab S9, up to 2026-12-23): the chroot, XFCE, GPU, sound, Chrome and Claude; Office 2108 with a personal
account and licence, recent files, opening and saving OneDrive files, *Save As* and *Browse* in OneDrive folders, scrolling, menu
animations, 150% scale.

**Checked on clean ARM64 machines at GitHub (no tablet, no GPU, no Microsoft account):**

- the published Soda package: Soda's own tests plus the Office fixes, before
  [the release](https://github.com/inaciopestana/soda_arm64/releases/tag/soda-office365-r1);
- **the installation of Office from scratch on Ubuntu 26.04 with the scripts of this repository**: dependencies, Soda, Office and the adjustments, in
  Portuguese ([1](https://github.com/inaciopestana/Office365_on_ARM64_Termux/actions/runs/51470482158), [2](https://github.com/inaciopestana/Office365_on_ARM64_Termux/actions/runs/51472865346)) and in English
  ([3](https://github.com/inaciopestana/Office365_on_ARM64_Termux/actions/runs/51472879937)). Word, Excel and PowerPoint opened in all three. The test stops at Office's
  first questions (sign-in and privacy), so no document was edited there. The question about Microsoft's terms was added after these runs and tested separately.

**From scratch on the author's tablet (2026-12-24, in progress):** with Termux reinstalled, `install-all.sh` went through Ubuntu, XFCE and the apps, and the desktop opened. The Office
stage then stopped on a folder left with the wrong owner, which is fixed in this version; the rest of that test is not finished yet.

**Simulated only:** the user-name question and the English version of the scripts, the keyboard and language choices, `x11-prefs`, the sound setting written by the script, the sign-in (real
keyring, simulated server) and the automatic download of Office's cloud fonts (simulated server).

**Never done yet:**

- the complete sequence of this repository, up to Office, on a clean tablet, or any of it by someone other than the author;
- **the first sign-in on a clean Office.** On the author's tablet the account and licence keys came from an earlier Office installation; here Office has
  to create them when you click *Sign in*;
- editing documents with the published Soda package: it joins, in one build, fixes that were confirmed on the tablet one by one;
- other models and firmwares, work or school accounts, the microphone.

If you try it, please open an issue saying what worked.

## Sources and credits

- Mesa with KGSL for containers: [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container).
- Termux:X11: [termux/termux-x11](https://github.com/termux/termux-x11).
- Temporary root: [DFRoot](https://github.com/diabl0w/DFRoot) and [KernelSU for Samsung](https://github.com/diabl0w/KernelSU/releases/tag/samsung-v2.2), both by diabl0w; a related tool is [Root My Galaxy](https://github.com/BuSung-dev/Root-My-Galaxy);
  third-party list: [awesome-temporary-root](https://github.com/fynks/awesome-temporary-root).
- **[Bottles](https://usebottles.com)** ([Soda](https://github.com/bottlesdevs/wine), the identity bridge and the recipe of Office
  dependencies): the base of part 2. It does not have to be installed; the parts used are included, with credit and licence, in
  [`office/bridge`](office/bridge/README.md).
- [Wine](https://www.winehq.org), [Valve's Wine/Proton](https://github.com/ValveSoftware/wine), [FEX-Emu](https://github.com/FEX-Emu/FEX),
  [ttv20/wine4office](https://github.com/ttv20/wine4office), [DejaVu fonts](https://dejavu-fonts.github.io/).

## Licences

This repository is licensed under the **[GNU General Public License v3.0](LICENSE)**, except for the third-party parts below, which keep their own licences:

- `office/bridge/`: GPL-3.0 (from Bottles). `office/patches/`: LGPL-2.1-or-later (Wine). `mesa/`: MIT (Mesa). `office/data/office-symbols-arm64.ttf`:
  Bitstream Vera/DejaVu licence. `apk/` and its patches: GPL-3.0 (Termux:X11).
- **No Microsoft software is distributed here.** Office is downloaded from Microsoft by Microsoft's own installer and needs your subscription.
