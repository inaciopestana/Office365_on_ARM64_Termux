# 09 — Modified Soda (Wine) + Office 365 — **to be documented**

This part will be added in a later session. This file marks the continuation point and lists what is
**already known** (a summary, with no installation instructions yet).

## Planned scope

1. Installation of **Bottles** (built from source; Flatpak does not work in the chroot) and the **Soda** runner (Wine + FEX, ARM64EC).
2. **Modified Soda** (a fork with patches for the ARM64 exception unwinder, PAC, composition, network/OneDrive, etc.) and how to build it on GitHub Actions.
3. Installation of **Office 365** (pt-BR) with the *Office Deployment Tool*; prefixes, launchers, 150% scaling.
4. Microsoft account login (identity bridge) and the keyring ([08](08-keyring.md)).

## Already known (summary)

- The Office apps did not open a window because of an infinite loop in Wine's ARM64 exception unwinder:
  `.pdata` records of the *link* type (Flag=3) were treated as packed data. The fix is a patch to `dlls/ntdll/unwind.c`.
- The CPU has `paca`/`pacg` but not `fpac`; a PAC authentication adjustment was also needed.
- Mesa 27.0.0-devel with driver threads can freeze Word (`GALLIUM_THREAD=0` as a workaround); see [05](05-gpu-mesa-kgsl.md).
- The author's working fork: `github.com/inaciopestana/soda_arm64`.

*Nothing here has been reproduced from this repository yet. Do not use this file as an installation guide.*
