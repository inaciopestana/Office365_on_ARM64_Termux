# Mesa (Turnip/KGSL) build used by the author

For Adreno 6xx, 7xx and 8xx GPUs. On any other the installation does not use it ([docs/05](../docs/05-gpu-mesa-kgsl.md#which-gpus)).

| | |
|---|---|
| File | `mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64.zip` (as received; it contains the `.tar.gz` and a `sha256sums.txt`) |
| SHA-256 of the zip | `42879d2c91df5f0e2cb7e648bb337b47df4774b21a8535e37b2a6a93cd3b2130` |
| SHA-256 of the inner `.tar.gz` | `d3a3c239479ceff587c956b472716816a519d0608445fb7167fcf70ee01d6d81` |
| What it says when it runs | `Mesa 27.0.0-devel (git-8a631f8c95)`; on the author's tablet, `FD740` in OpenGL and *Turnip Adreno (TM) 740* in Vulkan |
| Naming | same scheme as the releases of [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container) (`ubuntu_resolute_arm64`) |

It is lfdevs' source at `c49a0725` plus two fixes for freezes seen with Office under Wine, kept in [`patches/`](patches/):

| Patch | Fix |
|---|---|
| `0001-freedreno-kgsl-timestamp-wait-units.patch` | KGSL waits received nanoseconds where the kernel expects milliseconds |
| `0002-mesa-never-defer-glFenceSync-flush.patch` | a fence could stay unsent while another OpenGL context waited for it forever |

Built by the `Build Ubuntu resolute only` workflow of
[inaciopestana/mesa-for-android-container](https://github.com/inaciopestana/mesa-for-android-container/tree/fix/kgsl-wait-timeout), commit `8a631f8c9`, on 2026-12-21.
The full explanation, with what was measured, is in [docs/05](../docs/05-gpu-mesa-kgsl.md). Mesa is distributed under the MIT license.

`scripts/termux/install-all.sh` already uses this build.

## Use it by hand instead of the "newest release" that `fetch` downloads

```sh
# in Termux (no root), inside the repository checkout
cd mesa && sha256sum -c SHA256SUMS && unzip -o mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64.zip && cd ..
MESA_TARBALL="$PWD/mesa/mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64.tar.gz" \
MESA_SHA256=d3a3c239479ceff587c956b472716816a519d0608445fb7167fcf70ee01d6d81 \
  sh ~/ubuntu-chroot.sh fetch
```
`fetch` then skips the Mesa download and uses this tarball (the SHA-256 is checked when `MESA_SHA256` is set).
