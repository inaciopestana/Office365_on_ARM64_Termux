# 02b — Termux:X11 fork: no touchpad pinch-zoom, and a second monitor

The author does **not** use the stock Termux:X11 app. He uses a build of his fork that

- stops the tablet's **hardware touchpad** (the keyboard cover's trackpad) from zooming the X11 screen when you pinch on it;
- turns an external display (HDMI, DisplayPort or wireless) into a [**second monitor** of the desktop](#second-monitor), and shows things there [**at 100%**](#the-size-of-things-there), while the tablet
  keeps its scale;
- comes with [his settings](#termuxx11-settings-that-this-setup-expects) as defaults.

## The problem

With the stock app, a two-finger pinch on the trackpad zooms the whole X11 screen in and out, which is useless on a
desktop session driven by a keyboard cover. Pinch-zoom on the *on-screen* touch surface is still wanted.

## The fork

| Item | Value |
|---|---|
| Repository | [inaciopestana/termux-x11-no_pinch](https://github.com/inaciopestana/termux-x11-no_pinch) |
| Branch | **`no-touchpad-pinch-defaults`** (everything; the one installed here). `no-touchpad-pinch` has only the touchpad change, and `master` is plain upstream |
| Commit built | `cee45fc` (`30a54bd` for the older build) |
| Based on | upstream [termux/termux-x11](https://github.com/termux/termux-x11) `master` at `dc56088` (2026-11-10) |
| Android package id | still `com.termux.x11`, so `ubuntu-chroot.sh` needs no change |
| Patches in this repo, in this order | [`termux-x11-no-touchpad-pinch.patch`](../patches/termux-x11-no-touchpad-pinch.patch) (2 commits), [`termux-x11-defaults-author-settings.patch`](../patches/termux-x11-defaults-author-settings.patch), [`termux-x11-second-monitor.patch`](../patches/termux-x11-second-monitor.patch); all `git am`-ready |

### What the touchpad patch changes

Both are in `TouchInputHandler.java` (16 lines added, 2 removed):

1. **Ignore hardware touchpad pinch zoom.** The pinch detector is no longer fed events whose source is
   `SOURCE_TOUCHPAD` (or DeX events). Pinch-zoom stays available for on-screen touch and the extra-keys bar.
2. **Apply the captured-pointer transformation only to touchpad devices.** The rotation fix for captured pointers
   (`CapturedPointerTransformation`) now applies only to devices that advertise `SOURCE_TOUCHPAD`; a regular mouse is
   left untouched. With `AUTO` it follows the display rotation.

> Behavior is taken from reading the diff and its code comments; it was **not** re-tested on the device for this document.

## Second monitor

Connect an external display to the tablet, and the desktop gets a second monitor at the right of the main one: windows can be dragged there, and full-screen programs
cover only the monitor they are on. In PowerPoint, the slides go to the external display and the presenter view, with the notes and the next slide, stays on the tablet
([how](10-install-office.md#present-on-an-external-display)). Nothing has to be set up: the window opens there by itself and closes when the display is unplugged.

- The switch is *Preferences → Output → Use external display as a second monitor* (on by default). If you close that window, turn the switch off and on to bring it back.
- Mouse, touch and keyboard work on both displays.
- Connect the display before or after you type `start`. After it, the window can take some seconds to appear: DeX probably puts its own desktop above windows that open while it is starting, so the app
  opens the window again when it is covered or closed in the first minute, unless you have already used it. Builds before `93f9fd7` only worked when the display was connected first.
- The monitor has the size of that window. In the first builds it opened as a small one on a wireless TV through Samsung DeX (864x545 on a display of 1600x900). Builds since `93f9fd7` ask
  Android and DeX for the full screen, and on 31 December 2026 the window had the whole 1920x1080 of the display on the author's tablet. If it opens small on yours, making it bigger by hand makes the monitor bigger.
- Displays above 3440x1600 are drawn at half the resolution, to spare the GPU, before the scale below is applied.
- The order is fixed: the display settings of XFCE cannot move or resize the monitors. XFCE would ask what to do with each new display; `start` turns that question off, unless you have
  chosen something in *Settings → Display → Advanced*. On a desktop that is already open: `xfconf-query -c displays -p /Notify -n -t int -s 0`.

### The size of things there

The desktop of this installation is at 150%, for the small and dense screen of the tablet. On a TV or a monitor, which usually has fewer pixels, everything would be too large. So external displays show things
**at 100%**: with the desktop extended to them, and also when the whole desktop is only there. The tablet stays as it is.

- It applies to everything at once: XFCE, Office and other Windows programs. Programs that are already open change too, and nothing has to be restarted. Inkscape, which is larger than the rest on the
  tablet, [chooses its size when it opens](04-desktop-xfce-termux-x11.md#the-scale-of-inkscape).
- The setting is *Preferences → Output → Scale of the desktop, %*: the scale to undo. The default is 150; **100 turns this off**. If you chose another scale for the desktop, `start` tells it to the app.
- How: X has only one scale for all monitors, and Office reads it only when it opens. So the external display gets 1.5 times more pixels (1600x900 becomes 2400x1350, at most 3840x2160), and the GPU draws them
  smaller, which is a bit more work for it.
- **Sharpness.** A picture made smaller loses some of it. With the usual filter of GPUs letters were grey and uneven; since `cee45fc` a cubic filter does it, and the edges of small letters keep 92% to 96% of the
  contrast of a real 100% (before, 86%; measured with the text editor of XFCE in 1920x1080). If you still find them tiring, 120 in that setting shows things at 125%, and 100 gives full sharpness, with things at 150%.
- When Android only mirrors the tablet, nothing changes: it is the same picture.

### Wallpaper, panel and icons there

- The second monitor has **the wallpaper of the tablet** and **a copy of its panel**: menu, pinned and open programs, clock. The notification area stays on the tablet, since a desktop can have only one.
- **The icons of the desktop stay on the tablet.** You can drag one to the second monitor.
- With the whole desktop only on the external display, wallpaper, panel and icons are the ones of the tablet.
- Slide shows and other full-screen programs cover that panel, also while you use the presenter view on the tablet. For that it stays below the windows, so a window that you drag over it covers it.
- The copy of the panel is made again each time the desktop opens, so what you change in the panel of the tablet arrives there then; a program pinned in one of the two goes to the other one. If you edit or remove
  the second panel yourself (right click, *Panel → Panel Preferences*), it is left alone from then on. A new wallpaper goes there at once, unless you chose another one for that monitor.
- `tab-second-screen off`, in a terminal of the desktop, removes the panel from the next time the desktop opens; `tab-second-screen on` brings it back.

XFCE keeps all this by the name of the monitor. In the app of this repository the main one is always called `builtin`, wherever it is shown, and the second one `external`. Up to commit `ff8a9a9`, and in the official
app, the main one gets another name on an external display: there it had no wallpaper, and icons could end up on the wrong screen. [`tab-second-screen`](../scripts/chroot/tab-second-screen) does the rest: before XFCE
starts it writes the second panel and wallpaper in XFCE's settings, and during the session it follows the wallpaper.

It also tells programs which part of each monitor the panels leave free. XFCE only gives one area for all the monitors, with the height of the one of the tablet: on a second monitor with another height, a maximized
Word was cut some pixels above the panel. Wine, and so Office, reads the area of each monitor when a desktop publishes it (`_GTK_WORKAREAS_D0`), also with programs that were already open when the display was connected.

### How it works

Android gives an app one window per display, and Termux:X11 has one X screen. The X server now has a second RandR output: the X screen grows to the right, and the app draws that part in another
window, on the external display. Programs see an ordinary extended desktop. Two desktops side by side (`-tag`, which upstream has) would not do: a program cannot move from one X server to another.

**Tested:** on the author's tablet, with a Samsung TV through wireless DeX (connected before and after `start`, dragging windows, PowerPoint's slide show); and at each build on an Android 15 emulator with simulated
displays ([`.github/second-monitor`](https://github.com/inaciopestana/termux-x11-no_pinch/tree/no-touchpad-pinch-defaults/.github/second-monitor)): plugging and unplugging,
other sizes, touch and mouse on both, the main window hidden, the window covered by another one or by the desktop of the display, XFCE, Wine seeing one monitor, then two, and the smaller drawing, with its filter, on both kinds of external display.
The size of 100%, the sharper letters, the wallpaper, the panel, the icons and a maximized Word that reaches the panel were confirmed on the tablet too, after tests with the XFCE of Ubuntu 26.04 and two simulated monitors.
Without a record of a test: displays connected by cable, and other brands of tablet.

## The older build

| Item | Value |
|---|---|
| Workflow run | [Actions run 50492654955](https://github.com/inaciopestana/termux-x11-no_pinch/actions/runs/50492654955) — "Build", manual (`workflow_dispatch`) |
| Date / result | 2026-12-19, success |
| Artifacts | `termux-x11-universal-debug` (≈7.2 MB), `termux-x11-sharedUid-debug` (≈7.2 MB), `termux-companion packages` (≈11 KB), `termux-x11-unstripped-libraries-for-ndk-stack` (≈28 MB) |

**Artifacts expire.** GitHub deletes workflow artifacts after the repository's retention period (90 days by default),
and they can only be downloaded while signed in to GitHub. They were still available on 2026-12-23. Keep a copy of the APK
you use.

The two APKs from that run are stored in this repository: [`apk/`](../apk/) (with `SHA256SUMS`; see
[`apk/README.md`](../apk/README.md)). They have only the touchpad change.

## The build used (recommended)

[Run 53043788449](https://github.com/inaciopestana/termux-x11-no_pinch/actions/runs/53043788449)
(branch `no-touchpad-pinch-defaults`, commit `cee45fc`, 2026-12-31) also has the second monitor and other **default values**
for 12 preferences (the file `lorie/src/main/res/xml/preferences.xml`). The two APKs are in [`apk/`](../apk/) with the suffix `-defaults`:

- `termux-x11-universal-debug-defaults.apk`
- `termux-x11-universal-sharedUid-debug-defaults.apk`

Checked on the built files: `unzip -t` clean; package `com.termux.x11`, version code 15; **same signing
certificate** as the earlier APKs; and the 12 `defaultValue`s read back from the compiled `res/xml/preferences.xml`
have the new values (table below). This is why a fresh install already matches the screenshots below. Android shows which build is installed: in *Settings → Apps → Termux:X11*, the version has the commit
(`1.03.01-cee45fc-31.12.26`).

> **Defaults only apply when the app has no saved preferences** (fresh install, or after clearing the app's data).
> Updating over an existing install keeps what was saved. To force the values on any Termux:X11 (including the official
> nightly), use `su -c "sh ~/ubuntu-chroot.sh x11-prefs"` (see below).

## Which APK to install

- `termux-x11-universal-debug-defaults.apk` — the regular variant, **the one the author uses**.
- `termux-x11-universal-sharedUid-debug-defaults.apk` (artifact `termux-x11-sharedUid-debug`) — according to the upstream
  README, Android gives less CPU time to apps that are not on screen, and this variant runs as part of Termux itself so
  Termux is not slowed down while Termux:X11 is in front. Pick this one if you see slowdowns. It only works with the Termux app installed
  **from GitHub**, not from F-Droid (the signatures must match).
- The **companion package** (`.deb` / `.pkg.tar.xz`) is **not needed** here: `ubuntu-chroot.sh` starts the X server from
  the APK itself ([02](02-apps-and-termux.md)).

## Install (automatic: the install script asks)

`scripts/termux/install.sh` runs [`scripts/termux/install-x11.sh`](../scripts/termux/install-x11.sh) **first**.
It can also be run alone: `sh scripts/termux/install-x11.sh`. It does two things:

**1. Termux permissions, from the very start.** It needs two of them:

| Permission | Why | How it is granted |
|---|---|---|
| *Install unknown apps* (`REQUEST_INSTALL_PACKAGES`) | so Termux can hand an APK to Android's installer | with temporary root active (`su`): set automatically with `appops`; without root: the script opens the exact Settings screen and waits for you to turn it on |
| *All files access* (`MANAGE_EXTERNAL_STORAGE`) and storage | so Termux can read/write shared storage | with root: `appops`/`pm grant`; without root: `termux-setup-storage` plus the Settings screen |

Android **does not allow a normal app or script to grant these to itself**, so without root there are two taps to make.
The script prints the state Android reports after the request instead of assuming it worked, and carries on either way.
> Not verified on the device: whether your Termux build offers the *All files access* switch at all (Termux targets an
> old SDK and normally uses the legacy storage permission). The chroot's own storage binds run as root and do not
> depend on it. Samsung's *Auto Blocker* can also block sideloaded installs — turn it off if the install is refused.
> You can revoke both permissions again in Settings → Apps → Termux after everything is installed.

**2. Which Termux:X11?** It asks, with a short explanation of the difference:

1. **normal** — the official *nightly* build from [termux/termux-x11](https://github.com/termux/termux-x11), downloaded
   from GitHub (`.../releases/download/nightly/termux-x11-default-release.apk`, or `termux-x11-sharedUid-release.apk`; upstream
   renamed them in December 2026). Nothing to verify against (the nightly changes), so it prints the SHA-256 of what it downloaded. Pinch on the touchpad **zooms** the X11 screen.
2. **no_pinch** — the author's build from [`apk/`](../apk/) (the `-defaults` one: no touchpad pinch, a second monitor with things at 100% **and** the
   settings below preset), no internet needed; the SHA-256 is **checked against `apk/SHA256SUMS`** and the script
   refuses to install on a mismatch. (`X11_CHOICE=nopinch-plain` installs the older
   build, with only the touchpad change.)
3. **skip** — already installed, or you will install it yourself.

Then it installs the APK: with root through `pm install` (no screens); otherwise through `termux-open`, and you confirm
*Install* on the Android screen. It stops if the desktop is open, because replacing the app would take its screen away. **Signing:** upstream signs all its builds, the nightly included, with the test key kept in its own repository
(`testkey_untrusted.jks`), and the fork has the same file. The four APKs in `apk/` carry one and the same certificate. The official APK itself was not
downloaded to compare, but the builds should update over each other. What does **not** update over each
other are the **`universal`** and **`sharedUid`** variants (`sharedUid` declares `android:sharedUserId="com.termux"`): switching
between those needs an uninstall first — with root the script offers to do it. Uninstalling also clears the app's
saved preferences, which is what lets the new defaults apply.

Non-interactive use (for example from another script): `X11_CHOICE=normal|nopinch|nopinch-plain|skip`, `X11_VARIANT=universal|sharedUid`
(default `universal`), `NO_ROOT=1` (never call `su`), and `SKIP_X11=1` on `install.sh` to skip this whole step. Without a
terminal and without `X11_CHOICE` it skips the installation.

**To update** an existing installation to a newer build, log out of XFCE and run, in Termux (your settings are kept):

```sh
cd ~/Office365_on_ARM64_Termux && git pull && X11_CHOICE=nopinch sh scripts/termux/install-x11.sh
```

Manual alternative: copy the APK from [`apk/`](../apk/) (check it with `sha256sum -c SHA256SUMS`) and install it by hand.

> **Tested only with simulated commands** (a fake `su`, `pm`, `am`, `termux-open` and `curl`, run as an unprivileged user,
> including an interactive terminal session). On the tablet, the installation from scratch of 2026-12-24 went through this step and the desktop
> opened. On the next day the same tablet refused an APK handed to `pm install` through a pipe, so the script now copies it to `/data/local/tmp` first, which worked there.
> The other paths (without root, the nightly, `sharedUid`) were not tried on a real device.

## Termux:X11 settings that this setup expects

For the keyboard cover, the touchpad and the shortcuts to behave properly, **Termux:X11 must be configured as in the
screenshots below** (open the Termux:X11 app → *Preferences*). The `-defaults` APK already starts like this on a fresh
install; with any other APK (or an existing install) set it by hand or run `su -c "sh ~/ubuntu-chroot.sh x11-prefs"`.

| Section | Setting | Value |
|---|---|---|
| Keyboard | Show additional keyboard | **off** |
| Keyboard | Show IME with external keyboard | **off** |
| Keyboard | Prefer scancodes when possible | **on** |
| Keyboard | Hardware keyboard scancodes workaround | **off** |
| Keyboard | Intercept system shortcuts (Samsung DeX) | **on** |
| Keyboard | Pause key intercepting with Esc | **on** |
| Keyboard | Filter out Win key / Enforce char based input | off (as in the screenshots) |
| Pointer | Touchscreen input mode | Direct touch |
| Pointer | Capture external pointer devices | **on** |
| Pointer | Transform captured pointer | **Automatic (for touchpad)** (`at`) |
| Pointer | Enable tap-to-move | **off** |
| Pointer | Pan to follow cursor while zoomed in | **off** |
| Output | Fullscreen | **on** |
| Output | Use external display as a second monitor | **on** (only in this build) |
| Output | Scale of the desktop, % | **150** (only in this build): [external displays at 100%](#the-size-of-things-there) |
| Output | Resolution mode | native; filtering bilinear; orientation auto; PIP off; hide cutout off; idle timeout *System* |
| Other | Clipboard sharing | on (so `xclip` and copy/paste work between Android and the desktop) |
| Other | Store prefs for secondary displays separately | off |

The 12 values that differ from upstream's defaults, and what the fork's `-defaults` build changes them to
(preference key → old default → new default):

| Key | Old | New | Key | Old | New |
|---|---|---|---|---|---|
| `showAdditionalKbd` | true | **false** | `pointerCapture` | false | **true** |
| `showIMEWhileExternalConnected` | true | **false** | `transformCapturedPointer` | `no` | **`at`** |
| `preferScancodes` | false | **true** | `tapToMove` | true | **false** |
| `hardwareKbdScancodesWorkaround` | true | **false** | `zoomFollowsCursor` | true | **false** |
| `dexMetaKeyCapture` | false | **true** | `fullscreen` | false | **true** |
| `pauseKeyInterceptingWithEsc` | false | **true** | `touchMode` (touchscreen input mode) | `1` (trackpad) | **`3`** (direct touch) |

Screenshots (from the author's tablet, with an older build: the two settings of *Output* marked "only in this build" are not in them): [Keyboard (top)](img/termux-x11-keyboard-top.jpg) ·
[Keyboard (bottom)](img/termux-x11-keyboard-bottom.jpg) · [Pointer (top)](img/termux-x11-pointer-top.jpg) ·
[Pointer (bottom)](img/termux-x11-pointer-bottom.jpg) · [Output](img/termux-x11-output.jpg) · [Other](img/termux-x11-other.jpg)

![Keyboard](img/termux-x11-keyboard-top.jpg)
![Keyboard, scrolled](img/termux-x11-keyboard-bottom.jpg)
![Pointer](img/termux-x11-pointer-top.jpg)
![Pointer, scrolled](img/termux-x11-pointer-bottom.jpg)
![Output](img/termux-x11-output.jpg)
![Other](img/termux-x11-other.jpg)

### `x11-prefs`: apply these values to any installed Termux:X11 (needs temporary root)

```sh
su -c "sh ~/ubuntu-chroot.sh x11-prefs"
```
It force-stops the Termux:X11 app, makes a backup `com.termux.x11_preferences.xml.bak-<date>`, merges the 12 keys above
into `/data/data/com.termux.x11/shared_prefs/com.termux.x11_preferences.xml` (other keys are kept), restores the file's
owner/permissions/SELinux label, and prints the key results. It only writes inside that app's own data folder — no system
partition is touched. Without root: set the options by hand following the screenshots (the `termux-x11-preference
"key=value"` command of the companion package also works, but only while the Termux:X11 activity is open).
> Tested only against a fake `/data/data/com.termux.x11` (merge logic, backup, other keys preserved); **not run on the tablet**.

## Build it yourself

- **On GitHub Actions (what the author did):** fork [termux/termux-x11](https://github.com/termux/termux-x11), add the
  three patches on a branch (`git am patches/termux-x11-no-touchpad-pinch.patch patches/termux-x11-defaults-author-settings.patch patches/termux-x11-second-monitor.patch`),
  then run the **Build** workflow manually (Actions → Build → Run workflow) and download the APK from the run's artifacts.
- **Locally:** clone upstream with its submodules, apply the patches the same way and run `./gradlew assembleDebug`
  (JDK 17 with the Android SDK/NDK; the upstream workflow uses Temurin 17). Not tested for this document.

The patches apply cleanly on upstream `dc56088` (checked with `git am`). On newer upstream commits they may need a rebase.

> The APKs are tracked in git (about 14 MB each). A GitHub **Release** on the fork would be a lighter long-term home if the files change often.
