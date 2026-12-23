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

## Which APK to install

- `termux-x11-universal-debug.apk` — the regular variant, **the one the author uses**.
- `termux-x11-universal-sharedUid-debug.apk` (artifact `termux-x11-sharedUid-debug`) — according to the upstream
  README, Android gives less CPU time to apps that are not on screen, and this variant runs as part of Termux itself so
  Termux is not slowed down while Termux:X11 is in front. Pick this one if you see slowdowns.
- The **companion package** (`.deb` / `.pkg.tar.xz`) is **not needed** here: `ubuntu-chroot.sh` starts the X server from
  the APK itself ([02](02-apps-and-termux.md)).

## Install (automatic: the install script asks)

`scripts/termux/instalar.sh` runs [`scripts/termux/instalar-x11.sh`](../scripts/termux/instalar-x11.sh) **first**.
It can also be run alone: `sh scripts/termux/instalar-x11.sh`. It does two things:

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
   from GitHub (`.../releases/download/nightly/termux-x11-universal-debug.apk`). Nothing to verify against (the nightly
   changes), so it prints the SHA-256 of what it downloaded. Pinch on the touchpad **zooms** the X11 screen.
2. **no_pinch** — the author's build from [`apk/`](../apk/), no internet needed; the SHA-256 is **checked against
   `apk/SHA256SUMS`** and the script refuses to install on a mismatch. Touchpad pinch does **not** zoom.
3. **skip** — already installed, or you will install it yourself.

Then it installs the APK: with root through `pm install` (no screens); otherwise through `termux-open`, and you confirm
*Install* on the Android screen. If a Termux:X11 is already installed and was signed with a different key (switching
between 1 and 2 may do that), Android refuses the update and you must **uninstall the current one first** — with root the
script offers to do it.

Non-interactive use (for example from another script): `X11_CHOICE=normal|nopinch|pular`, `X11_VARIANT=universal|sharedUid`
(default `universal`), `NO_ROOT=1` (never call `su`), and `SKIP_X11=1` on `instalar.sh` to skip this whole step. Without a
terminal and without `X11_CHOICE` it skips the installation.

Manual alternative: copy the APK from [`apk/`](../apk/) (check it with `sha256sum -c SHA256SUMS`) and install it by hand.

> **Tested only with simulated commands** (a fake `su`, `pm`, `am`, `termux-open` and `curl`, run as an unprivileged user,
> including an interactive terminal session). It was **not run on the tablet**: root install, the Settings screens and the
> nightly download are untested on a real device.

## Build it yourself

- **On GitHub Actions (what the author did):** fork [termux/termux-x11](https://github.com/termux/termux-x11), add the
  patch (`git am patches/termux-x11-no-touchpad-pinch.patch`) on a branch, then run the **Build** workflow manually
  (Actions → Build → Run workflow) and download the APK from the run's artifacts.
- **Locally:** clone upstream with its submodules, apply the patch the same way and run `./gradlew assembleDebug`
  (JDK 17 with the Android SDK/NDK; the upstream workflow uses Temurin 17). Not tested for this document.

The patch applies cleanly on upstream `dc56088` (checked with `git am`). On newer upstream commits it may need a rebase.

> The APKs are tracked in git (about 14 MB each). A GitHub **Release** on the fork would be a lighter long-term home if the files change often.
