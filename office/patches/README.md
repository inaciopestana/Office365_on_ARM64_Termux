# Wine patches written for Office

Copies of the last patches of [inaciopestana/soda_arm64](https://github.com/inaciopestana/soda_arm64/tree/link-records-39-geometries/wine-tkg-userpatches)
(`*-office-01` to `*-office-26`). They apply, in the order below, on Valve's Wine `0509a0b6` **after** all the other patches of that folder.
Licence: LGPL-2.1-or-later, the same as Wine. The modified Soda already includes them; you only need them to rebuild it or to propose the fixes to Wine.

| # | Patch | Tests |
|---|---|---|
| 1 | `webservices-empty-element-wsz` | adds cases to `webservices:reader`; 7,492 checks, 0 failures with patch 2 |
| 2 | `webservices-read-chars-advance` | same |
| 3 | `oledb32-convert-byref-source` | adds cases to `oledb32:convert` |
| 4 | `ole32-storage-no-flush-readonly` | adds cases to `ole32:storage32`; 19,011 checks, 0 failures |
| 5 | `windows-ui-surface-scroll` | Soda's composition tests |
| 6 | `windows-ui-transform-parent-animations` | 470 checks of our own, 0 failures |
| 7 | `shell32-comdlg32-namespace-extension-folders` | `comdlg32:itemdlg` 1,281 and `shell32:ebrowser` 426 checks, 0 failures |
| 8 | `onlineid-retry-full-bridge-queue` | 14 requests at once against a queue of 4: 8 failed before, 0 after |
| 9 | `dxgi-frame-latency-waitable-object` | the calls of PowerPoint's slide show repeated by a program: 28 failures before, 0 after |
| 10 | `winex11-office-shadows-below-full-screen` | windows like Office's in xfwm4, with pictures of the screen before and after |
| 11 | `dwrite-smooth-text` | `dwrite:font`, `layout` and `analyzer`: about 373,000 checks, same results as before |
| 12 | `d2d1-antialiasing` | `d2d1:d2d1`: 17,153 checks, same results as before; a scene with text, shapes and curves compared by eye |
| 13 | `win32u-smooth-text-option` | menu text compared by eye |
| 14 | `winex11-office-shadows-invisible-and-below-other-programs` | windows like Office's in xfwm4 without a compositor: pictures alone, covered by another program and in full screen; resizing by the four edges |
| 15 | `win32u-layered-window-copies` | windows with layers drawn at random, the same pixels as before |
| 16 | `winex11-shared-memory-by-descriptor` | the same, with and without shared memory (Android's kernel has no SysV shared memory) |
| 17 | `windows-ui-draw-only-changed-layers` | 1,020 random changes, the same pixels as before. Only for Office versions newer than 2108 |
| 18 | `ntdll-arm64ec-older-fast-forward-sequence` | calls in both directions, in four threads: the same results, 138 → 2 ns |
| 19 | `win32u-window-tree-in-shared-memory` | 2 million answers compared with the server's while windows were created, moved and destroyed: all equal |
| 20 | `wined3d-keyed-mutex-without-waiting` | up to 4 devices passing 8 pictures around in random order, each picture checked: none wrong, no deadlock |
| 21 | `dwrite-keep-font-sizes-and-faces` | 1,080 labels measured and drawn: identical, 0.87 → 0.04 ms each |
| 22 | `win32u-window-animation-setting` | on by default, kept in the registry when a program changes it; on the tablet, a change of tab in Excel draws 39 frames instead of 4 or 5 when the answer is "yes" |
| 23 | `dwrite-color-glyphs-out-of-order` | the 5,520, 2,966 and 6,154 colored icons of three fonts of Office are all found (before: 2,775, 1,479 and 2,278), and drawn to compare by eye; a made-up font with its list out of order |
| 24 | `winex11-full-screen-window-at-its-monitor` | windows like the slides and the presenter view, on either of two monitors, with xfwm4: both stay where they were created (before, both ended at the monitor with the pointer) |
| 25 | `uiautomationcore-event-added-twice` | a program with two windows, like PowerPoint and its list of monitors: frozen before, not after |
| 26 | `win32u-winex11-second-monitor` | the layout reported for one and two monitors; a monitor plugged in and out with a program open, and with none |
| FEX | `fex-arm64ec-entry-l1-lookup` | applies on FEX `76adaa0f`: x64 Clang and Python with the same output as before |

Patches 15–17 gave no measurable gain with Office 365 (ARM64 hybrid, version 2108); 18–21 and the one for FEX are what made it [faster](../../docs/09-soda.md#faster-since-soda-office365-r4).

Tests 1–8 and part of 15–20 ran on x86-64, 9–26 on a real ARM64 machine at GitHub. On the tablet, 1–7, 9–14 and 22–26 were confirmed in use and 18–21 were
measured; 15–17 are in use, without a gain; what patch 8 avoids has only been simulated.
