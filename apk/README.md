# Termux:X11 APKs (fork without touchpad pinch-zoom)

Debug builds of [inaciopestana/termux-x11-no_pinch](https://github.com/inaciopestana/termux-x11-no_pinch),
branch `no-touchpad-pinch`, commit `30a54bd`, from
[Actions run 50492654955](https://github.com/inaciopestana/termux-x11-no_pinch/actions/runs/50492654955) (2026-12-19).
What the fork changes and how to install: [../docs/02b-termux-x11-no-pinch.md](../docs/02b-termux-x11-no-pinch.md).

| File | Used by the author? | APK SHA-256 |
|---|---|---|
| `termux-x11-universal-debug.apk` | **yes** | `51da399f8abc781013197feb0982025c2b59f9672f8b3c67966c2292c5114b50` |
| `termux-x11-universal-sharedUid-debug.apk` | no (alternative) | `cb244af4531dea6979b8189278de49582a7417e42bef52334e1f1a993afba811` |

Check after downloading: `sha256sum -c SHA256SUMS`.

The SHA-256 values GitHub/the author recorded for the downloaded **artifact `.zip` files** are different (they hash the zip, not the APK):

| Artifact zip | Zip SHA-256 |
|---|---|
| `termux-x11-universal-debug` | `53c886c38f89d1d9148256a602ec9602679e5923c7f9256eb7c7f82fb557b968` |
| `termux-x11-sharedUid-debug` | `b48b1d423d7ee5f013d5c9ccd8a1c44f2ea6643b2657ba2def609fd35f8f8952` |

These are **debug-signed** builds made by the author's own GitHub Actions run; they are not official Termux releases.
