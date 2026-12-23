# Mesa (Turnip/KGSL) build used by the author

| | |
|---|---|
| File | `mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64.zip` (as received; it contains the `.tar.gz` and a `sha256sums.txt`) |
| SHA-256 of the zip | `42879d2c91df5f0e2cb7e648bb337b47df4774b21a8535e37b2a6a93cd3b2130` |
| SHA-256 of the inner `.tar.gz` | `d3a3c239479ceff587c956b472716816a519d0608445fb7167fcf70ee01d6d81` |
| Reported by the running system | `Mesa 27.0.0-devel (git-406c855703)`, Turnip Vulkan 1.4.368, `FD740`, OpenGL 4.6 compat |
| Naming | same scheme as the releases of [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container) (`ubuntu_resolute_arm64`) |

The author says this is the Mesa build that copes with a loop seen with Office/Wine; **why it is used and any
differences from the upstream release are to be documented in the Office/Wine part** (separate session). Until then
this repository only keeps the exact file so it can be reproduced.

## Use it instead of the "newest release" that `fetch` downloads

```sh
# in Termux (no root), inside the repository checkout
cd mesa && sha256sum -c SHA256SUMS && unzip -o mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64.zip && cd ..
MESA_TARBALL="$PWD/mesa/mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64.tar.gz" \
MESA_SHA256=d3a3c239479ceff587c956b472716816a519d0608445fb7167fcf70ee01d6d81 \
  sh ~/ubuntu-chroot.sh fetch
```
`fetch` then skips the Mesa download and uses this tarball (the SHA-256 is checked when `MESA_SHA256` is set).
