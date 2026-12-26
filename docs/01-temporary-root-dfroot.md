# 01 — Root

Everything here needs root: the `chroot`, and the access to the GPU. The scripts only ask that `su -c id` in Termux shows `uid=0(root)`; where it comes from does not matter to them.

- **Your device already has root**, or an unlocked bootloader (KernelSU, Magisk): authorize Termux in its manager, do the test of [step 4](#procedure-summary-follow-the-readme-of-the-tool) and
  go on to [02](02-apps-and-termux.md). Not tested here.
- **The bootloader is locked**, as on the author's tablet: the rest of this page is about the temporary root that is used there.

## Temporary root: what it is and what it is not

- It is a **temporary root**: a kernel exploit loads **KernelSU** in memory. **Reboot and it is gone**; you repeat the procedure.
- It does **not** unlock the bootloader and does not write to any system partition. According to specialist press
  (Android Authority, about Root My Galaxy) it does not trip the Knox e-fuse. Not verified for DFRoot.
- It only works on **specific firmwares/kernels**. Check yours in [DEVICE.md](DEVICE.md) and in the tool's own lists.

## The tool: DFRoot

**[DFRoot](https://github.com/diabl0w/DFRoot)** (DirtyFrag, CVE-2026-43284) is what the author uses. It works together with a
root manager; for Samsung, its README points to a KernelSU fork by the same developer.

**What the author uses on the SM-X710:**

| Part | Version | File |
|---|---|---|
| DFRoot | **[`v4.7`](https://github.com/diabl0w/DFRoot/releases/tag/v4.7)** (2026-10-22, commit `49e992ef`) | `DFRoot_4.7.apk` |
| KernelSU for Samsung | **[`samsung-v2.2`](https://github.com/diabl0w/KernelSU/releases/tag/samsung-v2.2)** (2026-10-15, commit `b38f4096`) | `KernelSU_samsung-v2.2_32687-release.apk` |

SHA-256 of the two APKs, as shown on the release pages (`sha256sum FILE` to compare):

```
9e193ffdaada8577e14a04fb19403256b3fa4991fae1331c7956e083c098a7b1  DFRoot_4.7.apk
761dffad54ae080a4977971db7b04e2fc65c2d9b5e2336accca4a85661290a69  KernelSU_samsung-v2.2_32687-release.apk
```

Only the APKs are needed; the other files of the KernelSU release (`ksud`, `lkm-…`) are not installed by hand.

A related tool from the same family is [Root My Galaxy](https://github.com/BuSung-dev/Root-My-Galaxy)
(GhostLock, CVE-2026-43499). The public list
[awesome-temporary-root](https://github.com/fynks/awesome-temporary-root/blob/main/docs/devices/samsung.md)
shows the **SM-X710 `X710XXS6EZF1` (kernel 5.15.189)** as *Tested* with Root My Galaxy; use it as a fallback.

## Procedure (summary; follow the README of the tool)

1. Install the **DFRoot `v4.7`** app and then the **KernelSU `samsung-v2.2`** APK from the table above.
2. Open the tool, choose the manager (KernelSU) and run the exploit. If it fails, **try again** (it is probabilistic).
   If the log says *SUCCESS* but there is no root, DFRoot's README suggests turning off *Auto Soft Reboot* in its settings.
3. When KernelSU shows "root active", go to *Superuser* and **authorize Termux** (and only Termux). Termux must be installed already:
   [GitHub releases](https://github.com/termux/termux-app/releases), see [02](02-apps-and-termux.md).
4. In Termux, test:
   ```sh
   su -c id        # must show uid=0(root)
   ```
5. After every **reboot**, repeat steps 2–4. The chroot in `/data/local/ubuntu` is still there; only the mounts are gone.

## Safety

- Grant `su` to **Termux only**. Any authorized app has full control of the device.
- `ubuntu-chroot.sh` was written **not to touch partitions**: everything lives in `/data/local/ubuntu`, the chroot's
  `/dev` is a minimal tmpfs **without `/dev/block`**, `/sys` is mounted read-only, and `purge` refuses to delete while
  anything is mounted. See [03](03-chroot-ubuntu-2604.md).
- Do not install KernelSU modules without need; the DFRoot README warns that modules can cause a *bootloop* and
  describes ways to disable them.
- **Do not update the firmware**, and do not let the device update by itself: the flaw may be gone.
