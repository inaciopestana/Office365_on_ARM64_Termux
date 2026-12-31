# 07 — Chrome, Claude, ZapFast, PdfCraft, R and RStudio in the chroot

> **Status.** Chrome 159.0.8154.112 and Claude Desktop 19.39161.4 run on the author's tablet from the same sources that the apps menu
> uses, with the launchers shown below. The **menu itself** (`ubuntu-chroot.sh apps`) ran on the tablet in the installation from scratch of 2026-12-24.

## Chrome — the one command that works well

```sh
/usr/bin/google-chrome-stable --no-sandbox --test-type %U
```

- `--no-sandbox`: the chroot does not offer Chrome's sandbox (no usable *user namespaces*/suid here).
- `--test-type`: removes the `--no-sandbox` warning bar from the browser.
- **Open Chrome only this way.** Opening it through any other route (XFCE's default browser → `exo-open`, `xdg-open`, `Gio`)
  uses a different environment and **breaks the keys stored in the keyring** (see [08](08-keyring.md)).
- For scripts and programs that need to open a URL outside the desktop terminal, use the utility
  [`scripts/chroot/chrome-launch`](../scripts/chroot/chrome-launch): it copies the environment of the XFCE panel/session
  (`DISPLAY`, `DBUS_SESSION_BUS_ADDRESS`…) and opens Chrome with the exact command above.
  ```sh
  install -D -m 755 scripts/chroot/chrome-launch ~/.local/bin/chrome-launch
  chrome-launch https://example.com
  ```
  It only accepts addresses and file paths (nothing starting with `-` becomes a Chrome option).
- **Links clicked in other programs** (ZapFast, Claude…) also go through it. The apps menu creates a hidden launcher,
  `~/.local/share/applications/chrome-links.desktop`, and makes it the program for `http` and `https` in `~/.config/mimeapps.list` and
  XFCE's *Web Browser*, so `xdg-open`, `gio open` and `exo-open` end in the exact command above. A browser that you had already chosen there is left alone.

### Messages in the Termux terminal

Chrome and Electron dumped `glXGetMscRateOML` and `XFree86-VidModeExtension` repeatedly into the Termux terminal
(and the author suspected battery drain). `start-desktop` now redirects the desktop output to
`~/.desktop.log`, filtering those two messages ([04](04-desktop-xfce-termux-x11.md)). If something does not open, check that log.

### Install (apps menu, default: all)

`su -c "sh ~/ubuntu-chroot.sh apps"` ([04](04-desktop-xfce-termux-x11.md)) installs Chrome from Google's official arm64 package:

1. downloads `https://dl.google.com/linux/direct/google-chrome-stable_current_arm64.deb` (~125 MB), checks with `dpkg-deb` that it is
   the `google-chrome-stable` package for `arm64`, and installs it **through apt** so dependencies are resolved (the same
   package is also served from Google's apt repository, which the `.deb` registers);
2. installs `gnome-keyring` and `libsecret-1-0` if missing (see [08](08-keyring.md));
3. writes `~/.local/share/applications/google-chrome.desktop` (it overrides the system one) with **the author's validated command plus
   one addition: `--lang=<code>`**:
   `/usr/bin/google-chrome-stable --no-sandbox --test-type --lang=pt-BR %U` — the new-window and incognito entries get the same flags;
4. saves the code in `~/.config/tab-chroot/chrome-lang`, and `chrome-launch` adds the same `--lang=` when it opens Chrome.

**Interface language: default `pt-BR`.** Choose another in the menu, with `CHROME_LANG=en-US` (any code such as `es`, `fr`, `de`, `it`,
`ru`, `ja`, `zh-CN`, `pt-PT`), or later with `su -c "sh ~/ubuntu-chroot.sh chrome-language"`.
> `--lang` is Chrome's documented switch for the UI language on Linux, but **its effect on this setup was not tested**; it is the
> only change to the command the author validated. If you prefer to keep the command byte-for-byte, edit the `Exec=` lines.

### Confirmed on the tablet (2026-12-23)

- `google-chrome-stable` 159.0.8154.112-1 (arm64), from Google's apt repository `https://dl.google.com/linux/chrome-stable/deb/`
  (`Architectures: arm64`, key `/usr/share/keyrings/google-chrome.gpg`), the repository that the `.deb` registers.
- The user's launcher `~/.local/share/applications/google-chrome.desktop` has `Exec=/usr/bin/google-chrome-stable --no-sandbox --test-type %U`.
- Still to confirm: the effect of `--lang=`.

## Claude Desktop in the chroot

The apps menu (`claude`) uses Anthropic's **official apt repository** for Claude Desktop on Linux (public beta; Ubuntu/Debian,
amd64 and arm64):

1. fetches the signing key `https://downloads.claude.ai/claude-desktop/key.asc` and **refuses to continue unless its fingerprint is
   `31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE`**;
2. installs it to `/usr/share/keyrings/claude-desktop-archive-keyring.asc` and writes
   `/etc/apt/sources.list.d/claude-desktop.list`:
   `deb [arch=amd64,arm64 signed-by=…] https://downloads.claude.ai/claude-desktop/apt/stable stable main`;
3. `apt-get update && apt-get install claude-desktop`, plus `gnome-keyring`/`libsecret` (the app keeps your sign-in in the keyring);
4. copies the package's `.desktop` file to `~/.local/share/applications/` with **`--no-sandbox` added** to `Exec=` — the same reason
   as for Chrome (no usable sandbox in the chroot). The file is `com.anthropic.Claude.desktop`; the scripts from before 26 December 2026 did not recognize this name and did not make the copy
   (`su -c "APPS=claude sh ~/ubuntu-chroot.sh apps"` makes it, and so does an update). The author's own launcher uses exactly this: `Exec=claude-desktop --no-sandbox %U`. The app
   also refuses to run as root, so use it as the normal chroot user (the desktop already does).

Per Anthropic's documentation, *Cowork* needs KVM/QEMU, which the chroot does not have, and *Computer Use* is not available on Linux.
The EGL/Xlib warnings from Chrome/Electron are filtered by `start-desktop` as described above.

### Confirmed on the tablet (2026-12-23)

- `claude-desktop` 19.39161.4 (arm64) from `https://downloads.claude.ai/claude-desktop/apt/stable stable main`, launched with `--no-sandbox`; the
  sign-in is kept in the keyring ([08](08-keyring.md)).

Claude Code in the terminal is a different product and is not covered by this menu.

*Sources:* [Google's announcement of Chrome for ARM64 Linux](https://blog.google/chromium/bringing-chrome-to-arm64-linux-devices/),
[OMG! Ubuntu on the arm64 package](https://www.omgubuntu.co.uk/2026/07/chrome-arm64-linux-available), and
[Claude Desktop on Linux](https://code.claude.com/docs/en/desktop-linux) (Anthropic's documentation).

## ZapFast (WhatsApp)

[ZapFast](https://github.com/crmne/zapfast) is a native WhatsApp client (Rust, OpenGL, MIT licence) with official arm64 packages. It is installed by
default since 24 December 2026; to leave it out, choose the programs in [`setup.sh`](../setup.sh) or use `APPS=` ([04](04-desktop-xfce-termux-x11.md)).

> **It is not made by WhatsApp or Meta.** Its own documentation warns that an unofficial client may be against WhatsApp's terms and could get an account
> [restricted or suspended](https://zapfast.rocks/what-is-zapfast/#account-safety). Installing it does nothing to your account: that only starts when you link your phone.

- The apps menu (`zapfast`) does what [its own installer](https://zapfast.rocks/install) does: it downloads the key of the repository `https://pkgs.plenty.is/apt`,
  **refuses to continue unless the fingerprint is** `B0B95BF2B3E883399AD408210F7B5D50F63E25E8`, and writes `/etc/apt/keyrings/plenty.gpg` and
  `/etc/apt/sources.list.d/plenty.sources`. From then on it is updated together with Ubuntu (`apt upgrade`).
- If that repository does not answer, the installation goes on without ZapFast, and the repository is not left behind to disturb Ubuntu's updates.
- To link: open ZapFast from the menu and scan its code with the phone (*WhatsApp > Linked devices*).
- The messages stay on the tablet in an encrypted file whose key is in the keyring ([08](08-keyring.md)). If you delete the keyring, you have to link again.
- Closing the window leaves it running in the tray. To close it for good: `zapfast quit`, or *Quit* in the tray menu.
- To remove it: `sudo apt remove zapfast && sudo rm /etc/apt/sources.list.d/plenty.sources /etc/apt/keyrings/plenty.gpg`.

## PdfCraft

[PdfCraft](https://github.com/storytold/pdfcraft) is an open-source program (Rust, MIT or Apache-2.0) to read, comment, fill in, sign, edit, join and split PDFs, with official arm64 packages. It is
installed by default since 31 December 2026 (about 160 MB); its makers still call it an alpha, so keep a copy of an important file before you edit it.

- The apps menu (`pdfcraft`) adds the apt repository of its makers, `https://getartcraft.com/apt`, with their key (`2B76741B414AAD6CD33E631213A005C0B9D7C3ED`), which is written in `tab-apps`:
  `/etc/apt/keyrings/artcraft.gpg` and `/etc/apt/sources.list.d/artcraft.sources`. From then on it is updated together with Ubuntu (`sudo apt update && sudo apt upgrade`).
- **If you installed the `.deb` by hand:** version 0.23.2 does not add the repository, so it would never be updated. The installation command, run again, adds it and keeps your PdfCraft and its settings.
- PDF files open in it with a double click, unless you had already chosen another program for them (*right click → Open With → Set Default Application*).
- If that repository does not answer, the installation goes on without PdfCraft, and the repository is not left behind to disturb Ubuntu's updates.
- To remove it: `sudo apt remove pdfcraft && sudo rm /etc/apt/sources.list.d/artcraft.sources /etc/apt/keyrings/artcraft.gpg`.

## R and RStudio

Installed by default since 31 December 2026: about 500 MB to download and 2 GB in use. To leave them out, choose the programs in [`setup.sh`](../setup.sh) or use `APPS=`
([04](04-desktop-xfce-termux-x11.md)).

- **R** (`r`) comes from [the repository of CRAN for Ubuntu](https://cloud.r-project.org/bin/linux/ubuntu/), which is newer than the one of Ubuntu. Its key is only accepted with the fingerprint
  `E298A3A825C0D65DFD57CBB651716619E084DAB9`; it goes to `/etc/apt/keyrings/cran.asc`, and the repository to `/etc/apt/sources.list.d/cran.sources`. R is updated together with Ubuntu. If you had already
  added this repository by hand, yours stays. If it does not answer, R comes from Ubuntu.
- The menu shows only RStudio. The package of R adds an *R* to it, its console in a terminal, which is hidden here; typing `R` in a terminal still opens it. To have it in the menu: `sudo rm /usr/local/share/applications/R.desktop`.
- **RStudio** (`rstudio`) has no apt repository. The apps menu asks [the list of releases](https://dailies.rstudio.com/json-api) for the newest **stable** version for ARM64, and checks the SHA-256 of
  the file. The installation command, when you run it again to update, also brings a newer RStudio. A newer version that you installed by hand, such as a daily build, stays.
- Open it from the menu or with `rstudio` in a terminal. `/usr/local/bin/rstudio` adds `--no-sandbox` (as in Chrome) and the correction below.

**The error `A JavaScript error occurred in the main process ... write EFAULT`** is [a defect of Electron](https://github.com/electron/electron/issues/54742), which RStudio is built with, and it shows only on
ARM64 kernels with 39-bit addresses, the usual ones of Android. Electron gives every empty buffer an address outside of what such a kernel accepts, and the kernel refuses to write there, even with
nothing to write. RStudio does that when it opens. [`electron-empty-write.so`](../scripts/chroot/electron-empty-write/electron-empty-write.c), a small library loaded only into RStudio, gives the kernel an
address that it accepts. No file of RStudio is changed, so its updates do not undo it. R and the programs that you start from it do not receive it.

**Packages of R** come already compiled. CRAN itself has none compiled for Linux, and compiling them one by one takes long on a tablet, so R and RStudio are set to use
[Posit's mirror of CRAN](https://packagemanager.posit.co), which has them for this Ubuntu, ARM64 included: in a test at GitHub, tidyverse and
devtools with all that they need, 148 packages, took 35 seconds in RStudio. A package that the mirror does not have compiled is compiled on the tablet, as before.

- It is set in `/usr/lib/R/etc/Rprofile.site`, which also reads yours in `/etc/R/Rprofile.site`. The choice of mirror in RStudio (*Tools → Global Options → Packages*) has no effect while this one is set.
- To use CRAN and compile, or any other mirror, write in `~/.Rprofile`: `options(repos = c(CRAN = "https://cloud.r-project.org"))`.
- Some packages need a library of Ubuntu too, and say so when you load them (`cannot open shared object file`). For maps (`sf`, `terra`, `units`): `sudo apt install libgdal38 libudunits2-0`.
  For `magick`: `sudo apt install libmagick++-7.q16-5`. For `pdftools`: `sudo apt install libpoppler-cpp3`.

To remove them: `sudo apt remove rstudio r-base-core && sudo rm /usr/local/bin/rstudio ~/.local/share/applications/rstudio.desktop /etc/apt/sources.list.d/cran.sources /etc/apt/keyrings/cran.asc /usr/lib/R/etc/Rprofile.site /usr/local/share/tab-chroot/r-mirror-1`
and then `sudo dpkg-divert --rename --remove /usr/lib/R/etc/Rprofile.site`.
