# 01 — Temporary root (everything starts with DFRoot)

## What it is and what it is not

- It is a **temporary root**: a kernel exploit loads **KernelSU** in memory. **Reboot and it is gone**; you repeat the procedure.
- It does **not** unlock the bootloader and does not write to any system partition. According to specialist press
  (Android Authority, about Root My Galaxy) it does not trip the Knox e-fuse. Not verified for DFRoot.
- It only works on **specific firmwares/kernels**. Check yours in [DEVICE.md](DEVICE.md) and in the tool's own lists.

## The tool: DFRoot

**[DFRoot](https://github.com/diabl0w/DFRoot)** (DirtyFrag, CVE-2026-43284) is what the author uses. In its README you
choose the root manager (KernelSU; a Samsung fork is recommended by the guides) and tap *Run exploit*.

A related tool from the same family is [Root My Galaxy](https://github.com/BuSung-dev/Root-My-Galaxy)
(GhostLock, CVE-2026-43499). The public list
[awesome-temporary-root](https://github.com/fynks/awesome-temporary-root/blob/main/docs/devices/samsung.md)
shows the **SM-X710 `X710XXS6EZF1` (kernel 5.15.189)** as *Tested* with Root My Galaxy; use it as a fallback.
> ✏️ *To confirm by the author:* the exact DFRoot version and KernelSU manager version used.

## Procedure (summary; follow the README of the tool)

1. Install the **tool's app** and the **KernelSU manager** it recommends.
2. Open the tool, choose the manager (KernelSU) and run the exploit. If it fails, **try again** (it is probabilistic).
3. When KernelSU shows "root active", go to *Superuser* and **authorize Termux** (and only Termux).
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
- **Do not update the firmware**, and do not let the tablet update by itself.
