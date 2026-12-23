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

> ✏️ **Open:** the APK itself is **not in this repository yet** — the session that wrote this document could not
> download Actions artifacts (the download is served from a storage host that was blocked there). See
> [Adding the APK to this repository](#adding-the-apk-to-this-repository). Also to confirm: **which variant the author installs**
> (`universal` or `sharedUid`).

## Which APK to install

- `termux-x11-universal-debug.apk` — the regular variant.
- `termux-x11-universal-sharedUid-debug.apk` (artifact `termux-x11-sharedUid-debug`) — according to the upstream
  README, Android gives less CPU time to apps that are not on screen, and this variant runs as part of Termux itself so
  Termux is not slowed down while Termux:X11 is in front. Pick this one if you see slowdowns.
- The **companion package** (`.deb` / `.pkg.tar.xz`) is **not needed** here: `ubuntu-chroot.sh` starts the X server from
  the APK itself ([02](02-apps-and-termux.md)).

## Install

1. On a computer or the tablet, sign in to GitHub, open the run above, and download the artifact (a `.zip`); unzip it to get the `.apk`.
2. Install the APK on the tablet (allow installs from your file manager/browser if asked).
3. If Android refuses to install it over the stock Termux:X11 (for example because the signature differs), uninstall the stock one first.
4. Start the desktop as usual with `start`.

## Build it yourself

- **On GitHub Actions (what the author did):** fork [termux/termux-x11](https://github.com/termux/termux-x11), add the
  patch (`git am patches/termux-x11-no-touchpad-pinch.patch`) on a branch, then run the **Build** workflow manually
  (Actions → Build → Run workflow) and download the APK from the run's artifacts.
- **Locally:** clone upstream with its submodules, apply the patch the same way and run `./gradlew assembleDebug`
  (JDK 17 with the Android SDK/NDK; the upstream workflow uses Temurin 17). Not tested for this document.

The patch applies cleanly on upstream `dc56088` (checked with `git am`). On newer upstream commits it may need a rebase.

## Adding the APK to this repository

Not done yet (see above). To do it from a machine that can reach the artifacts:

```sh
mkdir -p apk
cp termux-x11-universal-sharedUid-debug.apk apk/        # and/or the universal one
sha256sum apk/*.apk | tee apk/SHA256SUMS
git add apk && git commit -m "Add Termux:X11 no-touchpad-pinch APK (run 50492654955)" && git push
```

A GitHub **Release** on the fork is a better long-term home for the file than git history or expiring artifacts.
