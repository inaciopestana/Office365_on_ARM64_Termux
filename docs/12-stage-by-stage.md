# 12 — Stage by stage, options and updates

The [installation command](../README.md#installation) does all of this with one command. This page is for doing it by hand, answering without questions, updating, or
installing only a part.

## What the single command does

[`setup.sh`](../setup.sh) checks root, asks everything at the beginning, selects Termux's main mirror and updates Termux (a fresh Termux with a new `git` and
old libraries fails with `CANNOT LINK EXECUTABLE`), downloads this repository to `~/Office365_on_ARM64_Termux` and calls
[`scripts/termux/install-all.sh`](../scripts/termux/install-all.sh), which runs the stages below and ends in `start`.

| Stage | Work on the author's tablet | Download |
|---|---|---|
| 1. Termux packages | 24 s | small |
| 2. Termux:X11 and the commands | a few seconds | none (the APK is in the repository) |
| 3. Ubuntu 26.04 and Mesa | about 30 s | about 150 MB |
| 4. XFCE and the other programs | 2 min (Papirus icons: 38 s, XFCE: 23 s) | about 480 MB with everything, plus, since 31 December, 160 MB of PdfCraft, 500 MB of R and RStudio and 100 MB of Inkscape |
| 5. Look of the desktop | not measured yet | 60 MB (Ubuntu's wallpapers) |
| 6. What Office needs from Ubuntu | 5 s | small |
| 7. Office, inside the desktop | about 5 min: Soda 23 s, Windows prefix 23 s, Windows components 1 min 25 s, Office 2 min 5 s, browser and settings 10 s, first opening less than 1 min | 230 MB (Soda) + about 3 GB (Office: 22 min on the author's connection) + 55 MB |

Measured on 2026-12-24, from the logs of a clean installation on a Galaxy Tab S9 (Snapdragon 8 Gen 2). To measure yours: `sh scripts/termux/install-report.sh`.

Space: **about 12 GB** once everything is downloaded: Office and its Windows prefix 5.6 (the apps 2.5, the cloud fonts 1.5, Windows itself 1.4, Click-to-Run and temporary files 0.2),
Soda 1.4, Ubuntu and its programs about 5 (2 of them are R and RStudio), Termux 0.4. The scripts delete what is only needed to install (0.6 GB of Ubuntu packages, and the packages of Ubuntu, Mesa, Soda, Gecko and of Microsoft's installer: about 0.4 GB). `office365 clean` shows the space that each part of Office uses.

## Answers without questions

Any of these before the command, for example `UBUNTU_USER=maria OFFICE_APPS=word,excel sh scripts/termux/install-all.sh`:

| Variable | Default | Values |
|---|---|---|
| `UBUNTU_USER` | asks | lowercase letters, digits, `_`, `-` |
| `OFFICE_APPS` | `word,excel,powerpoint` | also `outlook`, `onenote`, `access`, `publisher` (**never tested here**), or `none` |
| `OFFICE_LANG` | `pt-BR` | `en-US`, `es-ES`…; Chrome gets the same language |
| `KB` | `br` | `us`, `us-intl`, `pt`, `es`, `de`, `fr`, `it`, `gb`, or `"model layout"` |
| `LOOK`, `XFCE_DPI` | `author`, `144` | `plain` leaves XFCE as Ubuntu ships it; scale 96, 120, 144, 168 or 192 |
| `APPS` | `all` | `none` or a list ([04](04-desktop-xfce-termux-x11.md#optional-apps-ubuntu-chrootsh-apps)). The [OneDrive folder](13-onedrive.md) is the item `onedrive`; in the questions it has a line of its own |
| `X11_CHOICE` | `nopinch` | `normal`, `skip` ([02b](02b-termux-x11-no-pinch.md)); an installed Termux:X11 is kept |
| `GRAPHICS` | looks at the GPU | `adreno` or `software` ([05](05-gpu-mesa-kgsl.md#which-gpus)); only counts when Ubuntu is installed |
| `MESA=latest` | the build in `mesa/` | newest lfdevs release ([05](05-gpu-mesa-kgsl.md)) |
| `NO_START=1` | opens the desktop at the end | |

The answers are kept in `~/.office365-setup`, so running the command again does not repeat the questions. `ASK=1` asks again. The password and the acceptance of Microsoft's terms
are never kept there: they are asked again until Ubuntu and the Office stage have them. Without a terminal, the terms are asked in the desktop.

## By hand

```sh
# --- Termux (no root) ---
ln -sfn "$PREFIX/etc/termux/mirrors/default" "$PREFIX/etc/termux/chosen_mirrors"
pkg --check-mirror upgrade -y -o Dpkg::Options::=--force-confold && pkg install -y git
git clone https://github.com/inaciopestana/Office365_on_ARM64_Termux && cd Office365_on_ARM64_Termux
sh scripts/termux/bootstrap-termux.sh        # curl, tar, busybox, pulseaudio, unzip
sh scripts/termux/install.sh                 # asks which Termux:X11, installs it and ~/ubuntu-chroot.sh, start, chroot-audio and chroot-video
sh scripts/termux/install-termux-va.sh       # only with an Adreno GPU: decodes the video of scrcpy (docs/14)
sh scripts/termux/device-info.sh             # check build/kernel
sh ~/ubuntu-chroot.sh fetch                  # Ubuntu 26.04 rootfs and KGSL Mesa (for the Mesa used with Office, see mesa/README.md; without an Adreno GPU: MESA_TARBALL=none before sh)

# --- with root active and Termux authorized in its manager ---
su -c "sh $HOME/ubuntu-chroot.sh check"              # the line "graphics:" says who will draw
su -c "sh $HOME/ubuntu-chroot.sh install"            # extracts, installs base + Mesa; asks for your user name and password
su -c "sh $HOME/ubuntu-chroot.sh desktop-install"    # XFCE; offers the apps menu at the end
su -c "sh $HOME/ubuntu-chroot.sh apps"               # other programs, see docs/04. Office needs Chrome
su -c "sh $HOME/ubuntu-chroot.sh xfce-config"        # the author's look: panel, dock, wallpaper, 150% scale
su -c "sh $HOME/ubuntu-chroot.sh office"             # dependencies of Office; the rest runs in the desktop (docs/10)
su -c "sh $HOME/ubuntu-chroot.sh x11-prefs"          # only if your Termux:X11 is not the "-defaults" build (docs/02b)
start
```

## Update, or add an Office app later

Close the desktop and run the installation command again, or:

```sh
cd ~/Office365_on_ARM64_Termux && git pull && ASK=1 sh scripts/termux/install-all.sh
```

Finished stages are skipped and Office is not downloaded again. A newer Soda (232 MB), when there is one, is installed beside the old one (1.4 GB). At the end it asks about
the old ones; one is kept to [go back to](09-soda.md#going-back) unless you say otherwise. Programs that joined the default list later (xclip, ZapFast, Audacious, 7-Zip, PdfCraft, R, RStudio, Inkscape, the OneDrive folder) are installed too, unless you chose the programs one by one. If you add an Office app to the list, Microsoft's installer runs again only for it (not tested yet).
Nothing is ever removed by unticking it. Until 24 December 2026 the scripts were in Portuguese: an installation made with them is converted by itself.

An installed Termux:X11 is kept. To replace it with the newest build of this repository, see [02b](02b-termux-x11-no-pinch.md#install-automatic-the-install-script-asks), or choose it in item 6.

### Only Soda and the scripts of Office

In a terminal of the desktop, with Word, Excel and PowerPoint closed:

```sh
D="$(mktemp -d)" && curl -fL https://github.com/inaciopestana/Office365_on_ARM64_Termux/archive/refs/heads/main.tar.gz | tar -xz -C "$D" --strip-components=1 && python3 "$D/office/office365.py" adjust
```

It brings the newest scripts, installs a newer Soda if there is one, and does the adjustments again. Office, its documents and the sign-in are not touched.

## Only Office, on an Ubuntu 26.04 ARM64 that you already have

`sudo bash office/dependencies.sh`, then `python3 office/office365.py install` in a terminal of the desktop. Chrome for ARM64 must be installed. Other devices were
not tested.
