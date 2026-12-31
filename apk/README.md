# Termux:X11 APKs (fork: no touchpad pinch-zoom, second monitor)

Debug builds of [inaciopestana/termux-x11-no_pinch](https://github.com/inaciopestana/termux-x11-no_pinch).
What the fork changes and how to install: [../docs/02b-termux-x11-no-pinch.md](../docs/02b-termux-x11-no-pinch.md).

### The recommended build

Branch `no-touchpad-pinch-defaults`, commit `afb65a0`,
[Actions run 53029600455](https://github.com/inaciopestana/termux-x11-no_pinch/actions/runs/53029600455) (2026-12-31).
No pinch-zoom on the touchpad, a [second monitor](../docs/02b-termux-x11-no-pinch.md#second-monitor) on an external display, with things there at 100%, and 12 preference **defaults** of the author, which only apply on a
fresh install.

| File | Used by the author? | APK SHA-256 |
|---|---|---|
| `termux-x11-universal-debug-defaults.apk` | **yes** | `0a4a33634a370c1f8979e84026bbdc2bcccc0550aa657e05bf5dca12b6cf6313` |
| `termux-x11-universal-sharedUid-debug-defaults.apk` | no (alternative) | `d29baf14a5627cd59ca83736b6f3461b5a2836f30986b14129ed379ce24b868d` |

The workflow of that branch also pushes the built APKs to the fork's branch
[`built-apks-no-touchpad-pinch-defaults`](https://github.com/inaciopestana/termux-x11-no_pinch/tree/built-apks-no-touchpad-pinch-defaults) with a `SHA256SUMS`;
these two files come from there (hashes checked, same signing certificate as the other two).

### Older build (only the touchpad change)

Branch `no-touchpad-pinch`, commit `30a54bd`,
[Actions run 50492654955](https://github.com/inaciopestana/termux-x11-no_pinch/actions/runs/50492654955) (2026-12-19).

| File | APK SHA-256 |
|---|---|
| `termux-x11-universal-debug.apk` | `51da399f8abc781013197feb0982025c2b59f9672f8b3c67966c2292c5114b50` |
| `termux-x11-universal-sharedUid-debug.apk` | `cb244af4531dea6979b8189278de49582a7417e42bef52334e1f1a993afba811` |

The SHA-256 values GitHub/the author recorded for the downloaded **artifact `.zip` files** of this build are different (they hash the zip, not the APK):

| Artifact zip | Zip SHA-256 |
|---|---|
| `termux-x11-universal-debug` | `53c886c38f89d1d9148256a602ec9602679e5923c7f9256eb7c7f82fb557b968` |
| `termux-x11-sharedUid-debug` | `b48b1d423d7ee5f013d5c9ccd8a1c44f2ea6643b2657ba2def609fd35f8f8952` |

Check after downloading: `sha256sum -c SHA256SUMS`. These are **debug-signed** builds made by the author's own GitHub Actions run; they are not official Termux releases.
The source of each one is the commit named above.
