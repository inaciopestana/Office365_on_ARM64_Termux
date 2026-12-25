# 02b — Termux:X11 fork without touchpad pinch-zoom

The author does **not** use the stock Termux:X11 app. He uses a fork build that stops the tablet's **hardware
touchpad** (the keyboard cover's trackpad) from zooming the X11 screen when you pinch on it.

## The problem

With the stock app, a two-finger pinch on the trackpad zooms the whole X11 screen in and out, which is useless on a
desktop session driven by a keyboard cover. Pinch-zoom on the *on-screen* touch surface is still wanted.

## The fork

| Item | Value |
|---|---|
| Repository | [inaciopestana/termux-x11-no_pinch](https://github.com/inaciopestana/termux-x11-no_pinch) |
| Branch | `no-touchpad-pinch` (`master` is plain upstream) |
| Commit built | `30a54bd` |
| Based on | upstream [termux/termux-x11](https://github.com/termux/termux-x11) `master` at `dc56088` (2026-11-10) |
| Android package id | still `com.termux.x11` (only Java input code changed), so `ubuntu-chroot.sh` needs no change |
| Patch in this repo | [`patches/termux-x11-no-touchpad-pinch.patch`](../patches/termux-x11-no-touchpad-pinch.patch) (2 commits, `git am`-ready) |

### What the two commits change

Both are in `TouchInputHandler.java` (16 lines added, 2 removed):

1. **Ignore hardware touchpad pinch zoom.** The pinch detector is no longer fed events whose source is
   `SOURCE_TOUCHPAD` (or DeX events). Pinch-zoom stays available for on-screen touch and the extra-keys bar.
2. **Apply the captured-pointer transformation only to touchpad devices.** The rotation fix for captured pointers
   (`CapturedPointerTransformation`) now applies only to devices that advertise `SOURCE_TOUCHPAD`; a regular mouse is
   left untouched. With `AUTO` it follows the display rotation.

> Behavior is taken from reading the diff and its code comments; it was **not** re-tested on the device for this document.

## The build used

| Item | Value |
|---|---|
| Workflow run | [Actions run 50492654955](https://github.com/inaciopestana/termux-x11-no_pinch/actions/runs/50492654955) — "Build", manual (`workflow_dispatch`) |
| Date / result | 2026-12-19, success |
| Artifacts | `termux-x11-universal-debug` (≈7.2 MB), `termux-x11-sharedUid-debug` (≈7.2 MB), `termux-companion packages` (≈11 KB), `termux-x11-unstripped-libraries-for-ndk-stack` (≈28 MB) |

**Artifacts expire.** GitHub deletes workflow artifacts after the repository's retention period (90 days by default),
and they can only be downloaded while signed in to GitHub. They were still available on 2026-12-23. Keep a copy of the APK
you use.

The two APKs from that run are stored in this repository: [`apk/`](../apk/) (with `SHA256SUMS`; see
[`apk/README.md`](../apk/README.md)). **The author uses `termux-x11-universal-debug.apk`.**

### Newer build: same fork **with the author's settings as defaults** (recommended)

A second build, [run 51635043682](https://github.com/inaciopestana/termux-x11-no_pinch/actions/runs/51635043682)
(branch `no-touchpad-pinch-defaults`, commit `e7c308a`, 2026-12-24), changes only the **default values**
of 12 preferences ([`patches/termux-x11-defaults-author-settings.patch`](../patches/termux-x11-defaults-author-settings.patch),
the file `lorie/src/main/res/xml/preferences.xml`). The two APKs are in [`apk/`](../apk/) with the suffix `-defaults`:

- `termux-x11-universal-debug-defaults.apk`
- `termux-x11-universal-sharedUid-debug-defaults.apk`

Checked on the built files (not on the tablet): `unzip -t` clean; package `com.termux.x11`, version code 15; **same signing
certificate** as the earlier APKs; and the 12 `defaultValue`s read back from the compiled `res/xml/preferences.xml`
have the new values (table below). This is why a fresh install already matches the screenshots in the next section.

> **Defaults only apply when the app has no saved preferences** (fresh install, or after clearing the app's data).
> Updating over an existing install keeps what was saved. To force the values on any Termux:X11 (including the official
> nightly), use `su -c "sh ~/ubuntu-chroot.sh x11-prefs"` (see below).

## Which APK to install

- `termux-x11-universal-debug.apk` — the regular variant, **the one the author uses**.
- `termux-x11-universal-sharedUid-debug.apk` (artifact `termux-x11-sharedUid-debug`) — according to the upstream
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
2. **no_pinch** — the author's build from [`apk/`](../apk/) (the `-defaults` one: no touchpad pinch **and** the
   settings below preset), no internet needed; the SHA-256 is **checked against `apk/SHA256SUMS`** and the script
   refuses to install on a mismatch. Touchpad pinch does **not** zoom. (`X11_CHOICE=nopinch-plain` installs the older
   build without the preset settings.)
3. **skip** — already installed, or you will install it yourself.

Then it installs the APK: with root through `pm install` (no screens); otherwise through `termux-open`, and you confirm
*Install* on the Android screen. **Signing:** upstream signs all its builds, the nightly included, with the test key kept in its own repository
(`testkey_untrusted.jks`), and the fork has the same file. The four APKs in `apk/` carry one and the same certificate. The official APK itself was not
downloaded to compare, but the builds should update over each other. What does **not** update over each
other are the **`universal`** and **`sharedUid`** variants (`sharedUid` declares `android:sharedUserId="com.termux"`): switching
between those needs an uninstall first — with root the script offers to do it. Uninstalling also clears the app's
saved preferences, which is what lets the new defaults apply.

Non-interactive use (for example from another script): `X11_CHOICE=normal|nopinch|nopinch-plain|skip`, `X11_VARIANT=universal|sharedUid`
(default `universal`), `NO_ROOT=1` (never call `su`), and `SKIP_X11=1` on `install.sh` to skip this whole step. Without a
terminal and without `X11_CHOICE` it skips the installation.

Manual alternative: copy the APK from [`apk/`](../apk/) (check it with `sha256sum -c SHA256SUMS`) and install it by hand.

> **Tested only with simulated commands** (a fake `su`, `pm`, `am`, `termux-open` and `curl`, run as an unprivileged user,
> including an interactive terminal session). On the tablet, the installation from scratch of 2026-12-24 went through this step and the desktop
> opened; the other paths (without root, the nightly, `sharedUid`) were not tried on a real device.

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

Screenshots (from the author's tablet): [Keyboard (top)](img/termux-x11-keyboard-top.jpg) ·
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
  patch (`git am patches/termux-x11-no-touchpad-pinch.patch`) on a branch, then run the **Build** workflow manually
  (Actions → Build → Run workflow) and download the APK from the run's artifacts.
- **Locally:** clone upstream with its submodules, apply the patch the same way and run `./gradlew assembleDebug`
  (JDK 17 with the Android SDK/NDK; the upstream workflow uses Temurin 17). Not tested for this document.

The patch applies cleanly on upstream `dc56088` (checked with `git am`). On newer upstream commits it may need a rebase.

> The APKs are tracked in git (about 14 MB each). A GitHub **Release** on the fork would be a lighter long-term home if the files change often.
