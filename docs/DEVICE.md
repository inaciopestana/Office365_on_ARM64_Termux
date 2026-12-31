# The reference device, and others

## The author's tablet

Everything that these guides say was measured or tested on a device refers to this one:

| Item | Value |
|---|---|
| Model | Galaxy Tab S9 Wi-Fi, `SM-X710` (Snapdragon 8 Gen 2, Adreno 740) |
| Build (`ro.build.display.id`) | `BP4A.251205.006.X710XXS6EZF1` |
| Firmware / bootloader | `X710XXS6EZF1` (the `S6` is bootloader **binary 6**) |
| Android / One UI | Android 16 (SDK 36), One UI 8.5 |
| Security patch | 2026-06-05 |
| CSC | `ZTO` |
| **Kernel** | `5.15.189-android13-8-33413632-abX710XXS6EZF1` — `#1 SMP PREEMPT Thu Jun 18 02:34:07 UTC 2026` |
| Architecture | `aarch64`, **4 KB** pages, with `paca pacg` (no `fpac`) and `i8mm`, `bf16`, `bti` |

**With a temporary root, do not update the firmware** (turn off automatic updates): it depends on the exact build.

Output of `scripts/termux/device-info.sh` on the author's tablet (2026-12-23, Termux without root; the `selinux=` and `kgsl=` lines are left out):

```
model=SM-X710
build=BP4A.251205.006.X710XXS6EZF1
bootloader=X710XXS6EZF1
pda=X710XXS6EZF1
android=16 sdk=36
oneui=80500
patch=2026-06-05
csc=ZTO
kernel=5.15.189-android13-8-33413632-abX710XXS6EZF1
kernel_build=#1 SMP PREEMPT Thu Jun 18 02:34:07 UTC 2026
arch=aarch64 pagesize=4096
Features : fp asimd evtstrm aes pmull sha1 sha2 crc32 atomics fphp asimdhp cpuid asimdrdm jscvt fcma lrcpc dcpop
           sha3 sm3 sm4 asimddp sha512 asimdfhm dit uscat ilrcpc flagm sb paca pacg dcpodp flagm2 frint i8mm bf16 bti
```

Notes:

- Pages are **4 KB** (`pagesize=4096`; `getconf` is not installed in Termux by default — `pkg install getconf`).
  `selinux=` comes out empty without root: `getenforce` only answers with root; the `check` command of
  `ubuntu-chroot.sh` (with root) shows SELinux.
- **One UI 8.5** = `ro.build.version.oneui=80500`. **Binary 6** = the `6` in `X710XXS6EZF1`.
- The CPU has `paca pacg` but **not** `fpac` (relevant to Wine/ARM64EC, see [09](09-soda.md)).
- A third-party list ([awesome-temporary-root](https://github.com/fynks/awesome-temporary-root/blob/main/docs/devices/samsung.md))
  shows the same firmware `X710XXS6EZF1` with kernel `5.15.189` and the *Root My Galaxy* loader, marked *Tested*.
  The full kernel string above is the one measured on the author's device.

## Other devices

| Device | GPU | Graphics | Root | Result |
|---|---|---|---|---|
| Galaxy Tab S9 Wi-Fi, `SM-X710` | Adreno 740 | accelerated | temporary, DFRoot | everything of the [verification status](../README.md#verification-status) |

The list only has devices that somebody used. To add yours, whether it worked or not, open an [issue](https://github.com/inaciopestana/Office365_on_ARM64_Termux/issues) with the output below, the
kind of root and what worked. The output has no serial number, account or name, only the model, the firmware and the processor.

What is expected, from what the scripts need:

| | Expected |
|---|---|
| Adreno 6xx, 7xx and 8xx (Snapdragon) | accelerated, as on the author's tablet; see [which GPUs](05-gpu-mesa-kgsl.md#which-gpus) |
| Mali, Immortalis (MediaTek Dimensity, Exynos, Tensor), Xclipse (Exynos), PowerVR, Adreno 5xx and older | works with the processor drawing, slower. Among Samsung's tablets, the Tab S10+, S10 Ultra and S11 have [MediaTek chips](https://www.mediatek.com/tek-talk-blogs/mediatek-powers-the-new-samsung-galaxy-tab-s11-series) |
| Kernel with 16 KB memory pages | the desktop only: [FEX](https://www.fedoraproject.org/wiki/Changes/FEX), which runs the x86 part of Office, needs 4 KB. The installation stops and says so |
| 32-bit processor or 32-bit Termux | does not work |
| Other brands | nothing in the scripts depends on Samsung. What was done because of it does no harm elsewhere: the [`sudo` bridge](03-chroot-ubuntu-2604.md#sudo-does-not-work-samsung-defex--the-bridge), for example |

## How to collect yours

In **Termux** (not in the chroot, which has no `getprop`):

```sh
sh scripts/termux/device-info.sh | tee ~/device-info.txt
```

## Why it matters

- Temporary root ([docs/01](01-temporary-root-dfroot.md)) only works on certain **builds/kernels**. If you update the firmware you may lose it.
- In the author's history, an accidental update to bootloader binary 6 made the *OEM unlock* option disappear; that is
  why the route is temporary root plus **turning automatic updates off** (*Settings → Software update →
  Auto download*: off).
