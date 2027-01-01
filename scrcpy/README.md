# scrcpy 5.2 for Ubuntu 26.04 ARM64

[scrcpy](https://github.com/Genymobile/scrcpy) does not publish a build for ARM64 Linux, and the one of Ubuntu 26.04 is older (3.3.4). This is version 5.2, used by the author on the tablet. How to use
it: [docs/14](../docs/14-scrcpy.md).

| | |
|---|---|
| File | `scrcpy_5.2_ubuntu26.04_arm64.deb` (package version `5.2-0local3`) |
| SHA-256 | `b6c0f924023963d8ca521fa35c985b3fba6f325778e06a2d8f887252f0491c00` |
| Source | tag [`v5.2`](https://github.com/Genymobile/scrcpy/tree/v5.2), commit `ac19d5fc07d4fa6c14afd90c9f882952f7a5b59b`, with [`vaapi-device.patch`](vaapi-device.patch) and [`grab-keyboard.patch`](grab-keyboard.patch) |
| The part that runs on the other device | the official `scrcpy-server-v5.2`, unchanged (SHA-256 `24c077cb675b72adfa759e9d46a561585201a999fba172e196de85c71aae7e56`) |
| Licence | Apache-2.0, in `/usr/share/doc/scrcpy/copyright` of the package |

**The correction** (`vaapi-device.patch`). To decode with VA-API, scrcpy looks for the GPU in `/dev/dri`, which does not exist in a chroot on Android. With the patch, the variable `SCRCPY_VAAPI_DEVICE` says which device to
use (`/dev/kgsl-3d0` here). Without the variable nothing changes.

**The addition** (`grab-keyboard.patch`): the option `--grab-keyboard`. In full screen every key goes to the other device, also those that the desktop takes (Alt+Tab, Alt+F4, Super) and the shortcuts of
scrcpy. Only left Alt+F stays here: it leaves full screen, and there everything is as before. scrcpy and Samsung DeX use it when opened from the menu. Besides, F1 to F12, Insert, Print Screen and
combinations like Ctrl+1 now reach the other device; the original ignores them or sends them as text.

**To build it again**, on an ARM64 Ubuntu 26.04: `bash build.sh` (the packages it needs are in its first lines). This package was built that way, on a clean machine.
