# scrcpy 5.2 for Ubuntu 26.04 ARM64

[scrcpy](https://github.com/Genymobile/scrcpy) does not publish a build for ARM64 Linux, and the one of Ubuntu 26.04 is older (3.3.4). This is version 5.2, used by the author on the tablet. How to use
it: [docs/14](../docs/14-scrcpy.md).

| | |
|---|---|
| File | `scrcpy_5.2_ubuntu26.04_arm64.deb` (package version `5.2-0local2`) |
| SHA-256 | `64bc0fe2b287df8437a8b73ddd449bc288519f19bbac58507057502e9f3790e4` |
| Source | tag [`v5.2`](https://github.com/Genymobile/scrcpy/tree/v5.2), commit `ac19d5fc07d4fa6c14afd90c9f882952f7a5b59b`, with [`vaapi-device.patch`](vaapi-device.patch) |
| The part that runs on the other device | the official `scrcpy-server-v5.2`, unchanged (SHA-256 `24c077cb675b72adfa759e9d46a561585201a999fba172e196de85c71aae7e56`) |
| Licence | Apache-2.0, in `/usr/share/doc/scrcpy/copyright` of the package |

**The correction.** To decode with VA-API, scrcpy looks for the GPU in `/dev/dri`, which does not exist in a chroot on Android. With the patch, the variable `SCRCPY_VAAPI_DEVICE` says which device to
use (`/dev/kgsl-3d0` here). Without the variable nothing changes.

**To build it again**, on an ARM64 Ubuntu 26.04: `bash build.sh` (the packages it needs are in its first lines). Built that way on a clean machine, the program came out with the same instructions as
the one of this package. The only thing missing there is `/usr/bin/scrcpy-va`, a small script of the author that the installation replaces with [its own command](../scripts/chroot/scrcpy-launch).
