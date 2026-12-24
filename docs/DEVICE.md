# Reference device and how to collect yours

Output of `scripts/termux/info-dispositivo.sh` on the author's tablet (2026-12-23, Termux without root; the `selinux=` and `kgsl=` lines are left out):

```
modelo=SM-X710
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

## How to collect yours

In **Termux** (not in the chroot, which has no `getprop`):

```sh
sh scripts/termux/info-dispositivo.sh | tee ~/info-dispositivo.txt
```

## Why it matters

- Temporary root (docs/01) only works on certain **builds/kernels**. If you update the firmware you may lose it.
- In the author's history, an accidental update to bootloader binary 6 made the *OEM unlock* option disappear; that is
  why the route is temporary root plus **turning automatic updates off** (*Settings → Software update →
  Auto download*: off).
