# Office 365 on ARM64 Android devices, via Termux

**[➜ Installation](#installation)** · **[Daily use](#daily-use)** · [Which devices](#which-devices) · [Root](#step-0--root) · [Update, options](docs/12-stage-by-stage.md) · [Troubleshooting](docs/TROUBLESHOOTING.md) · [What was tested](#verification-status)

**Office 365 (ARM64 hybrid, version 2108)**: Word, Excel and PowerPoint on **Ubuntu 26.04 ARM64**, inside a chroot on an **Android tablet or phone with root**: XFCE desktop on Termux:X11, a personal
Microsoft account, OneDrive folders and saving to OneDrive, OneDrive as a folder of the desktop, on demand, and an external display as a second monitor, with its own scale and PowerPoint's presenter view.
On **Adreno 6xx, 7xx and 8xx** GPUs (Snapdragon) the drawing is **accelerated** by the driver that comes here; with any other GPU it is done in **software**. No virtual machine: a modified Soda (Wine 11 + FEX, ARM64EC) runs the Windows programs.

**About the 2108:** it is the number of the version, from August 2021 (build 14326.20348), not an edition such as Office 2021. It is one of the first with official ARM64 code. *Hybrid* because Word, Excel and
PowerPoint run as native ARM64 code (Microsoft calls it ARM64EC) next to some parts that are still x64, and only those are translated. It is also the one that ran best here ([more](docs/11-office-internals.md#version-2108-what-the-number-is-and-why-this-one)).

**Made and tested on a Galaxy Tab S9 Wi-Fi (SM-X710)**, the [reference device](docs/DEVICE.md) of these guides. The scripts are not tied to that model and adapt to the GPU they find, so other
devices should work, but nobody has confirmed one yet. If you try, [tell how it went](docs/DEVICE.md#other-devices).

<a name="quick-start"></a>

## Installation

**One command installs everything**: Ubuntu, the desktop, the graphics driver and Office.

### 1. Before you start

- **Your device** is ARM64 ([which ones](#which-devices)) and has **root** ([step 0](#step-0--root)), with Termux authorized in the root manager (KernelSU, for example).
- **Termux**, from [its releases page on GitHub](https://github.com/termux/termux-app/releases): in the release marked *Latest*, open *Assets* and install the file that ends in
  `arm64-v8a.apk`. Do not use the Play Store version.
- About **17 GB free** and a **Microsoft 365 subscription of your own**.

### 2. Open Termux and paste this command

> [!IMPORTANT]
> ```sh
> bash -c "$(curl -fsSL https://raw.githubusercontent.com/inaciopestana/Office365_on_ARM64_Termux/main/setup.sh)"
> ```
> Paste it as it is, without `su`. If something fails, run it again: it continues from where it stopped. To update later, close the desktop and run it again too.

It asks your user name and password for Ubuntu and shows a list of what will be installed. **Enter** accepts it, or type a number to change something, such as which Office
apps you want (Word, Excel and PowerPoint by default), the language (Brazilian Portuguese by default), the keyboard and the scale of the screen. The last question is whether you accept [Microsoft's terms](https://www.microsoft.com/useterms) for Office. Then you can leave the
device alone: the desktop opens by itself and Office is installed there.

### 3. Sign in

- At the end Chrome opens: sign in to your Microsoft account. If a window asks for a password for a new *keyring*, you may leave it blank ([more](docs/08-keyring.md)).
- Open **Word** from the *Office 365* menu, click **Sign in** and type the same account.
- To see your OneDrive in the file manager, click **OneDrive** in Thunar's side pane, double-click **Open OneDrive** and sign in. Files are only downloaded when you
  open them ([more](docs/13-onedrive.md)). Done.

From now on, you open and close the desktop as in [Daily use](#daily-use).

**How long it takes:** about 8 minutes of work on the author's tablet, plus downloading about 5 GB (Office alone took 22 minutes there). It uses about 12 GB in the end,
1.5 of them the cloud fonts of Office, downloaded in the background after you close the first app. The largest of the other programs are R and RStudio (2 GB);
to leave them out, type **5** in that list.

Doing it by hand, other options, updating and adding apps later: [12 – stage by stage](docs/12-stage-by-stage.md). Messages and solutions:
[Troubleshooting](docs/TROUBLESHOOTING.md).

## Daily use

### Open the desktop

> [!TIP]
> Open Termux, type this and press Enter:
> ```sh
> start
> ```
> The desktop opens by itself, in the Termux:X11 app. If the device was restarted and its root is temporary, do [step 0](#step-0--root) again first.

### Close the desktop

> [!WARNING]
> Save your documents and choose **Applications → Log Out**, then **Log Out** in the window that appears.
> Do not close Termux before it says that Ubuntu is closed.

![Applications menu with Log Out at the end, and the window where Log Out is chosen again](docs/img/xfce-log-out.png)

Then go back to Termux. After a few seconds it should show this:

```
==> session closed
==> closing Ubuntu's programs and unmounting it (a few seconds)...
==> Ubuntu is closed and unmounted. You can close Termux. To open it again: start
```

**With the last line, everything is closed.** Other messages above these are normal. If it shows something else at the end:

- *something is still mounted*, or *another terminal is using Ubuntu*: leave Ubuntu in the other Termux sessions and type `start stop`;
- the desktop does not respond and you cannot log out: press **Ctrl+C** in Termux. It closes everything in the same way.

### Only the command line

To open Ubuntu's command line with your user, without the desktop, or in another Termux session while the desktop is open:

```sh
start start
```

`exit` leaves it. If the desktop is not open, `start stop` then closes Ubuntu. For a root shell: `start root`.

## Which devices

| | What it needs |
|---|---|
| **Processor** | 64-bit ARM (ARM64), with the usual 4 KB memory pages |
| **Root** | any that gives Termux the command `su` ([step 0](#step-0--root)) |
| **GPU** | **Adreno 6xx, 7xx or 8xx** (Snapdragon): accelerated, with the driver that comes in this repository ([docs/05](docs/05-gpu-mesa-kgsl.md#which-gpus)). **Any other** (Mali, Immortalis, Xclipse, PowerVR, older Adreno): drawn by the processor (software), which works but is slower |
| **Space** | about 17 GB free |

You do not have to choose: the installation looks at the GPU and sets up one or the other by itself.

## Step 0 — root

Without root there is no `chroot` and no access to the GPU. Any root should do, as long as Termux is authorized in its manager.

The author's tablet has a **locked bootloader** (the *OEM unlock* option is not available), so it uses a **temporary root**: a kernel exploit that loads KernelSU in memory. The tool is
**[DFRoot v4.7](https://github.com/diabl0w/DFRoot/releases/tag/v4.7)**, with KernelSU for Samsung `samsung-v2.2` ([docs/01](docs/01-temporary-root-dfroot.md)). It lasts **until the next
reboot**; afterwards you simply repeat the procedure. It only works on some devices and firmwares. The usual root of a device with an unlocked bootloader (KernelSU, Magisk) was not tested here.

## Repository map

This repository has the scripts and the step-by-step guides to repeat it.

| Part | Content | Guides |
|---|---|---|
| **1** | Root → Termux → Ubuntu 26.04 chroot → XFCE → GPU → Chrome/Claude/ZapFast/PdfCraft/RStudio/Inkscape/scrcpy | [01](docs/01-temporary-root-dfroot.md)–[08](docs/08-keyring.md), [14](docs/14-scrcpy.md) |
| **2** | Modified Soda (Wine) → Office 365 (ARM64 hybrid, version 2108) → Microsoft account → OneDrive | [09](docs/09-soda.md)–[11](docs/11-office-internals.md), [13](docs/13-onedrive.md) |
| | Everything by hand, options, updates | [12](docs/12-stage-by-stage.md) |

What was really tested, and what was not, is in [Verification status](#verification-status).

> **Warning.** This runs as root, in a `chroot` with access to the GPU, and a *temporary* root relies on a kernel flaw.
> Nothing here touches system partitions, but **you take the risk** for your own device. The scripts were only used on the
> author's tablet; on any other device, review everything before running it.

| Path | What it is |
|---|---|
| [`setup.sh`](setup.sh) | The single command of the [installation](#installation) |
| [`docs/DEVICE.md`](docs/DEVICE.md) | **Reference device**: the author's tablet (model, build, kernel, CPU), why its firmware must not be updated, and the list of other devices, with how to add yours |
| [`docs/01-temporary-root-dfroot.md`](docs/01-temporary-root-dfroot.md) | Step 0: root, and the temporary one of the author's tablet |
| [`docs/02-apps-and-termux.md`](docs/02-apps-and-termux.md) | Termux, Termux:X11, KernelSU and how to prepare them |
| [`docs/02b-termux-x11-no-pinch.md`](docs/02b-termux-x11-no-pinch.md) | Termux:X11 fork: second monitor on an external display, with its own scale, wallpaper and panel; no pinch-zoom on the touchpad (build, patches, install; APKs in `apk/`) |
| [`docs/03-chroot-ubuntu-2604.md`](docs/03-chroot-ubuntu-2604.md) | All the commands, how the chroot is built, the safety decisions, the `sudo` "bridge" |
| [`docs/04-desktop-xfce-termux-x11.md`](docs/04-desktop-xfce-termux-x11.md) | XFCE, keyboard, theme, the other programs, the scale of Inkscape, icons in the title bars, tweaks |
| [`docs/05-gpu-mesa-kgsl.md`](docs/05-gpu-mesa-kgsl.md) | Which GPUs are accelerated, **why a modified Mesa** (KGSL), version, how to check, how to update |
| [`docs/06-storage-and-audio.md`](docs/06-storage-and-audio.md) | Internal/SD storage in the chroot and PulseAudio |
| [`docs/07-chrome-and-claude.md`](docs/07-chrome-and-claude.md) | Chrome (exact command), Claude, ZapFast (WhatsApp), PdfCraft, R and RStudio in the chroot |
| [`docs/08-keyring.md`](docs/08-keyring.md) | Keyring (gnome-keyring): how it is set up, with or without a password |
| [`docs/09-soda.md`](docs/09-soda.md) | The modified Soda (Wine + FEX): what was fixed, download, how to build |
| [`docs/10-install-office.md`](docs/10-install-office.md) | Installing and using Word, Excel and PowerPoint |
| [`docs/11-office-internals.md`](docs/11-office-internals.md) | How the launcher, the sign-in and each adjustment work |
| [`docs/12-stage-by-stage.md`](docs/12-stage-by-stage.md) | The same installation by hand, answers without questions, updating, time and space measured |
| [`docs/13-onedrive.md`](docs/13-onedrive.md) | OneDrive as a folder in Thunar: files are only downloaded when you open them |
| [`docs/14-scrcpy.md`](docs/14-scrcpy.md) | scrcpy: another Android device in a window, with the video decoded by the chip (Termux:VA); and Samsung DeX of a phone, without an HDMI adapter |
| [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) | Common messages and what to do |
| [`apk/`](apk/) | APKs of the Termux:X11 fork (universal = the one in use, and sharedUid; `-defaults` = the recommended build, the others an older one) with SHA-256 |
| [`patches/`](patches/) | The three patches of the Termux:X11 fork, on upstream `dc56088`: `termux-x11-no-touchpad-pinch.patch`, `termux-x11-defaults-author-settings.patch` (12 preference defaults) and `termux-x11-second-monitor.patch` |
| [`mesa/`](mesa/) | The exact Mesa 27.0.0-devel (Turnip/KGSL) build the author runs, its two patches, SHA-256 and how to use it (`MESA_TARBALL`) |
| [`scrcpy/`](scrcpy/README.md) | scrcpy 5.2 for Ubuntu 26.04 ARM64, its patches, SHA-256 and how to build it |
| [`termux-va/`](termux-va/README.md) | Termux:VA 0.1.0, which decodes the video of scrcpy with the chip: its package, its source and SHA-256 |
| [`office/`](office/) | Office installer and launcher, sign-in bridge (from Bottles), crash guard, symbol font, Wine patches |
| [`config/xfce/`](config/xfce/) | The author's XFCE configuration (panel, Docklike, clock, wallpaper, 150% DPI, xfwm4, Thunar), applied by default |
| [`config/audacious/`](config/audacious/README.md) | The author's Audacious settings, for a new installation |
| [`docs/img/`](docs/img/) | Screenshots (Termux:X11 settings, XFCE shortcut dialog, log out) |
| [`scripts/ubuntu-chroot.sh`](scripts/ubuntu-chroot.sh) | Chroot manager (runs as root via `su`) |
| [`scripts/termux/`](scripts/termux/) | `start`, `chroot-audio`, `chroot-video` (Termux:VA), installers (`install-all.sh` = everything, `install.sh`, `install-x11.sh`, `install-termux-va.sh`, `install-via-adb.sh`), `bootstrap-termux.sh`, `device-info.sh`, `install-report.sh` (time of each stage and space used; with `--sign-in`, what `network-check.py` finds about the first sign-in) |
| [`scripts/chroot/`](scripts/chroot/) | Run **inside** the chroot: `tab-apps` (apps menu, keyboard, Chrome language, XFCE config), `tab-session-init` (first-session shortcut), `chrome-launch`, `onedrive-folder`, `wine-soda` (the `wine` command), `tab-theme` (light or dark, like the theme of XFCE), `tab-second-screen` (wallpaper, panel and room for maximized windows on the second monitor), `thunar-hidden` (hides the files that Windows creates by itself), `audacious-tray` (play/pause button, songs open in the tray), `electron-empty-write` (lets RStudio open on Android's kernels), `inkscape-launch` and `inkscape-scale` (one scale for all of Inkscape), `scrcpy-launch` (the `scrcpy` command), `samsung-dex` (DeX of a Samsung phone, shown by scrcpy), `xfwm4-icons` (whole icons in the title bars), `gpu-info.sh` |
| [`.github/`](.github/) | `office-rehearsal`: installs Office from scratch on a clean Ubuntu 26.04 ARM64 machine and opens the three apps |
| [`LICENSE`](LICENSE) | GPL-3.0 ([exceptions](#licences)) |

## Verification status

**Used on the author's tablet** (Galaxy Tab S9, up to 2027-01-01): the chroot, which unmounts itself when you log out, XFCE, GPU, sound, Chrome and Claude; Office 365 (ARM64 hybrid, version 2108) with a personal
account and licence, recent files, opening and saving OneDrive files, *Open* and *Save As* in the file window of Ubuntu, with files of the tablet and of OneDrive, scrolling, menu
animations, 150% scale, PowerPoint's slide show, smooth letters and shapes, Excel's animations, the ribbon icons with all their colors, Office's icons on files, no black frame over the other programs, the OneDrive folder in Thunar, scrcpy showing another device (Android 10, without sound), chosen by itself, with the video decoded by the chip, the DeX of a Galaxy S9 (One UI 2.5, rooted) and of a Galaxy S25 (One UI 8.5) in full screen, without an adapter, RStudio (opened with the correction, on a daily build of 2027.01), Inkscape with all of it enlarged, whole icons in the title bars, and a wireless TV as a second monitor (connected before or after the desktop is open), with the slides of PowerPoint on it and the presenter view on the tablet, everything there at 100% while the tablet stays at 150%, the wallpaper and the panel there too, sharper letters since the build `cee45fc` of Termux:X11, and a maximized Word that reaches the panel of that monitor.

**Checked on clean ARM64 machines at GitHub (no tablet, no GPU, no Microsoft account):**

- **the installation in Termux, from the first stage to the open desktop**, with a simulated Android ([run](https://github.com/inaciopestana/Office365_on_ARM64_Termux/actions/runs/52008251658)). Pretending to be a
  device without Adreno: XFCE and OpenGL drawn by the processor. Pretending to have one: the same files and settings as before the scripts chose by themselves, without drawing, since there is no GPU there;
- the published Soda package: Soda's own tests plus the Office fixes, before
  [the release](https://github.com/inaciopestana/soda_arm64/releases/tag/soda-office365-r10);
- the second monitor of Termux:X11, on an Android emulator with simulated displays ([02b](docs/02b-termux-x11-no-pinch.md#second-monitor));
- the wallpaper, the panel and the icons with two monitors, in the XFCE of Ubuntu 26.04 (on a PC, with two simulated monitors): plugging, unplugging, a full-screen window over the panel, changes made by hand, and a maximized window like Office's, in Wine, on monitors of different heights;
- the icons in the taskbar and in the menu, and Thunar's bookmarks, in a real XFCE panel with windows of the published Soda;
- the icons of doc, xls and ppt files in Thunar and on the desktop, with pictures made for the test in place of Office's;
- ZapFast: installed from its repository, opened up to the code that links the phone (no account was linked), and its links opening in Chrome;
- Inkscape, with screenshots of its toolbars, menus, panels and preferences at 100%, 125%, 150% and 200%, and the scale it chooses on the tablet and on an external display (on a PC, with simulated monitors);
- the icons in the title bars, with the real RStudio;
- R and RStudio (stable and daily): new, updated and installed by hand before, under the refusal of an Android kernel, with plots and with compiled and ready-made packages;
- scrcpy and Termux:VA in a simulated Termux, new and on top of an installation where both were put by hand: `start` turns Termux:VA on and Ubuntu reaches it, scrcpy chooses the device, and everything is
  unmounted at the end. Without a real decoder nor a second device. The sound library of scrcpy
  was heard in a PulseAudio like Termux's;
- Samsung DeX with pretend phones, one that talks as the real Galaxy S9 did and one with Android 16 and 17: its window, the list of phones and the choices of each one, ntfy links, both ports, the virtual display, the display that the phone simulates for floating windows, the mirror, root never used where it is off, and the setting of the phone going back in every way out;
- the OneDrive folder in Thunar, with the `sudo` of the chroot and a stand-in for Microsoft's servers: listing and thumbnails download nothing, changes made in the cloud, uploads,
  crash, lost connection, expired sign-in, and the lists being ready when the desktop opens;
- the window *Office settings*: each option, also with an app open or while Wine is getting ready;
- Wine waiting for the next Office app, with the published Soda and a stand-in for Office: opening, closing, two apps, a click while it is getting ready, a crash, a dead bridge, a change of theme, logging out and in, and the update from the version of before;
- the file window of Ubuntu in Windows programs, with the published Soda and a program that imitates Office: open, save and replace in folders of Ubuntu, in Portuguese, and the one of Wine when it is chosen;
- the update from the Soda of before (`soda-office365-r9`) to the newest one, going back and returning, with a stand-in for Office;
- **the installation of Office from scratch on Ubuntu 26.04 with the scripts of this repository**: dependencies, Soda, Office and the adjustments, in
  Portuguese ([1](https://github.com/inaciopestana/Office365_on_ARM64_Termux/actions/runs/51470482158), [2](https://github.com/inaciopestana/Office365_on_ARM64_Termux/actions/runs/51472865346)) and in English
  ([3](https://github.com/inaciopestana/Office365_on_ARM64_Termux/actions/runs/51472879937)). Word, Excel and PowerPoint opened in all three. The test stops at Office's
  first questions (sign-in and privacy), so no document was edited there. The question about Microsoft's terms was added after these runs and tested
  separately; since 2026-12-26 it is asked at the beginning, in Termux, which was tested with a simulated Termux and not yet on the tablet.

**From scratch on the author's tablet (2026-12-24):** Termux reinstalled and a new Ubuntu: XFCE, the other programs, Soda, Office, the account in Chrome, **the first sign-in on a clean
Office**, and opening a OneDrive document all worked. Two things needed help and were changed afterwards: a folder with the wrong owner stopped the Office stage once, and *Sign in* did nothing in
the first opening of Word. The cloud fonts were downloading by themselves from Microsoft's real server.

**From scratch once more, with the single command, on the same day:** the questions, the English scripts and all the stages ran to the end without help, and the account signed in without
leaving the desktop, but only on a later try. That led to the cause: [a server of Microsoft that does not answer](docs/11-office-internals.md#the-first-opening). The launcher now looks for one that
does. Word on the tablet then used the address chosen by the launcher in three openings out of three, and the list arrived in 7 s; the bad server did not come up in those minutes.

**From scratch a third time, on 2026-12-26**, with the Ubuntu of before deleted: it went to the end, with the look of the desktop applied by default. Claude opened in white, which was corrected on the same day.

**Simulated only, or not confirmed yet:** installing with a choice of Office apps other than the default, `x11-prefs`, and the keyboard and language choices.

**Never done yet:**

- any of this by someone other than the author;
- Outlook, OneNote, Access and Publisher;
- long use of the newest Soda: `soda-office365-r10` is from 2 January 2027. Its two changes only touch the opening of the apps; the one of PowerPoint was measured on the tablet on top of `soda-office365-r9`, in use since the day before;
- a device other than the author's: another Adreno GPU, one without Adreno, a root other than the temporary one of [step 0](#step-0--root);
- work or school accounts, the microphone.

If you try it, please open an issue saying what worked.

## Sources and credits

- Mesa with KGSL for containers: [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container).
- Termux:X11: [termux/termux-x11](https://github.com/termux/termux-x11).
- Video decoded by the chip: [Termux:VA](https://github.com/lfdevs/termux-va), by lfdevs (GPL-3.0). [scrcpy](https://github.com/Genymobile/scrcpy), by Romain Vimont (Genymobile).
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
  Bitstream Vera/DejaVu licence. `apk/` and its patches: GPL-3.0 (Termux:X11). `scrcpy/`: Apache-2.0 (Genymobile and Romain Vimont). `termux-va/`: GPL-3.0 (lfdevs).
- **No Microsoft software is distributed here.** Office is downloaded from Microsoft by Microsoft's own installer and needs your subscription. The icons of Word, Excel and PowerPoint, and those of
  their files, come from your own installation; the one of the *Office 365* menu is downloaded from [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Microsoft_365_(2022).svg) (public domain there, a
  trademark of Microsoft).
