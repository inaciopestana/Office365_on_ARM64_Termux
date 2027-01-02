# Wine patches written for Office

Copies of the last patches of [inaciopestana/soda_arm64](https://github.com/inaciopestana/soda_arm64/tree/link-records-39-geometries/wine-tkg-userpatches)
(`*-office-01` to `*-office-41`). They apply, in the order below, on Valve's Wine `0509a0b6` **after** all the other patches of that folder.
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
| 27 | `kernelbase-registry-notification-status` | the address given to the registry is still valid after the call returns (it was on the stack) |
| 28 | `ntdll-valid-relative-security-descriptor` | 13 security descriptors, right and wrong ones |
| 29 | `d2d1-combine-geometry` | shapes joined, cut and subtracted; 0 failures |
| 30 | `ntdll-server-shutdown-connect` | programs opened while the previous server closes, before and after it answers |
| 31 | `winex11-program-window-class` | the class of the window of each program, read in xfwm4 |
| 32 | `dwrite-non-breaking-hyphen` | not tested on its own here |
| 33 | `dwrite-family-replacement` | not tested on its own here |
| 34 | `win32u-maximized-frame` | a window with its own title bar in xfwm4, compared pixel by pixel: before, the hidden frame was visible and a click arrived 4 pixels away |
| 35 | `winex11-surface-flush-state` | menus with shadows and the slide show window: the same pictures as before; 60 menus in a row |
| 36 | `sppc-not-supported` | the licensing functions that Wine does not have return an error, and no licence or grace period is made up |
| 37 | `winex11-restore-maximized` | a maximized window minimized and restored by its own program, 6 times, and windows of other kinds |
| 38 | `comdlg32-file-dialogs-of-the-desktop` | `comdlg32:itemdlg` and `filedlg`, 1,564 checks: 0 failures without the program; a program like Office, with types, buttons, events, folders of Ubuntu and a simulated cloud folder, also when opening files by their Unix path fails, as it does inside Office |
| 39 | `win32u-palette-messages` | a program that answers like PowerPoint, next to two windows that do not answer: 6.0 s → 0 to change the focus; a screen of 256 colors behaves as before |
| 40 | `d2d1-shape-shaders-ready` | the same bytes that the compiler gives (`WINEDEBUG=+d2d` compares them), the same picture; the first Direct2D device of a program: 440 → 1 ms on a PC |
| 41 | `kernelbase-find-one-name` | `kernel32:file`, 571,000 checks: the same result as before; 1,894 files, in the case of their name and in the other: the same answers as the listing of the folder; 0.097 → 0.008 ms each on ARM64 |
| FEX | `fex-arm64ec-entry-l1-lookup` | applies on FEX `76adaa0f`: x64 Clang and Python with the same output as before |

Patches 15–17 gave no measurable gain with Office 365 (ARM64 hybrid, version 2108); 18–21 and the one for FEX are what made it [faster](../../docs/09-soda.md#faster-since-soda-office365-r4).

27–35 come from the official Soda 11.0-40 to 11.0-43 ([bottlesdevs/wine](https://github.com/bottlesdevs/wine); the number of each issue is in the patch); 34 and 35 are adapted to 14, 24 and 26. 37 to 41 are ours.
With 36, `zz-sppc-application-policies` left the fork: it came from the official Soda 39 and told Office that its licence was always in a grace period.

Tests 1–8, part of 15–20, 31, 34, 35, 37, 39–41 and part of 38 ran on x86-64, 9–30, 36 and 38–41 on a real ARM64 machine at GitHub. On the tablet, 1–7, 9–14 and 22–26 were confirmed in use and 18–21 were
measured; 15–17 are in use, without a gain; 27–37 are in use since 31 December 2026, and 38 since 1 January 2027; 39 and 41 were measured there on 2 January 2027, and the time that 40 takes away too; what patch 8 avoids has only been simulated.
