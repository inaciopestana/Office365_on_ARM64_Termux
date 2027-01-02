# 09 — The modified Soda (Wine 11 + FEX for ARM64)

**Soda** is the Wine build made by the [Bottles](https://usebottles.com) developers. On ARM64 it joins Wine (native ARM64 and ARM64EC code)
with [FEX-Emu](https://github.com/FEX-Emu/FEX), which runs the x86/x64 parts of Windows programs. Almost all of Office 365 (ARM64 hybrid, version 2108) is
native ARM64EC code; the x64 part is small, but both call each other all the time. ([What this version is](11-office-internals.md#version-2108-what-the-number-is-and-why-this-one).)

The official Soda 38/39 for ARM64 did not run Office on this tablet: first no window opened, then came crashes, freezes and OneDrive
errors. The author's fork, [inaciopestana/soda_arm64](https://github.com/inaciopestana/soda_arm64) (branch
`link-records-39-geometries`), adds the fixes. **Nothing in Office was modified**: every fix is in Wine or in the sign-in bridge.

## Get it

You normally do not need to: the Office installer ([10](10-install-office.md)) downloads and checks it. By hand:

1. Download **`soda-office365-arm64.zip`** from the [releases of the fork](https://github.com/inaciopestana/soda_arm64/releases).
2. `unzip soda-office365-arm64.zip && bash soda-office365-arm64/install.sh` (no arguments). It goes to `~/.local/share/bottles/runners/` if that
   folder exists, otherwise to `~/.local/share/office365/runners/`, and never touches another runner.

The zip has everything in one place: the complete runner, the second `windows.ui.dll` explained below, all the source patches, and
the checksums. The `-symbols` file of the release is only for debugging.

## What was fixed for Office

The patches are in the fork's `wine-tkg-userpatches/` folder and are applied in alphabetical order on Valve's Wine `0509a0b6`. The last ones (`*-office-01` and on) are
also copied in [`office/patches/`](../office/patches/README.md), with the one for FEX.

| Where | Defect in Wine | What you saw in Office |
|---|---|---|
| `ntdll` (unwinder) | ARM64 `.pdata` *link records* (Flag = 3) read as packed data: endless loop | no window ever opened |
| `ntdll` (unwinder) | pointer signatures (PAC) authenticated with the wrong key | freeze right after opening |
| `windows.ui`, `d2d1` | missing Composition and Direct2D features (shapes, clips, shadows, `Size` expressions) | blank or stale areas, crash when a shadow was created |
| `winex11` | composition layers raised above dialogs | "Save As" open but hidden behind Word; flicker |
| `wined3d` | wait of ~292 years for a GPU fence | freeze ([05](05-gpu-mesa-kgsl.md)) |
| `netprofm` | "online" required a default gateway in the main routing table, which Android does not have | OneDrive, recent files and AutoSave disabled |
| `webservices` | an optional string present but empty came back as NULL | "OneDrive – Personal" missing in Save As |
| `webservices` | `WsReadChars` did not stop at the end of the element | "Can't access this folder right now" |
| `oledb32` | conversion from a value passed by reference | crash when opening a OneDrive file |
| `ole32` | a read-only storage was flushed | crash when opening a OneDrive file |
| `shell32`, `comdlg32` | the file dialog only knew Wine's own folders | *Browse* and *Save As* showed lines without names in OneDrive |
| `comdlg32` | the file dialog was always the one of Wine (new option `WINE_FILE_DIALOG`) | *Open* and *Save As* did not look or work like the rest of the desktop ([now](11-office-internals.md#the-window-that-opens-and-saves-files), since `soda-office365-r9`) |
| `win32u` | every change of focus told all the windows about the color palette, and waited for those that do not answer | PowerPoint stood still for 4 seconds while opening ([below](#powerpoint-opens-in-half-the-time-since-soda-office365-r10)) |
| `d2d1` | its own shaders, always the same, were compiled in each program | 0.4 to 0.5 s of the main thread at every opening of Word, Excel and PowerPoint |
| `kernelbase`, `ntdll` | to find one file by its exact name, its folder was opened and listed | 1 s of each opening of Word, which looks for 1,483 fonts ([below](#word-checks-its-fonts-faster-since-soda-office365-r11)) |
| `windows.ui` | `ParentForTransform`, expression parameters and transform animations ignored | the page did not scroll (version 2105) |
| `onlineid` | a request failed at once when the sign-in bridge's queue was full | warning triangle on the account, at random |
| `dxgi` | `SetMaximumFrameLatency()` not implemented for Direct3D 10 and 11 | PowerPoint's slide show was a white screen |
| `winex11` | Office's shadow windows stayed above full-screen windows | a black rectangle over the slide show |
| `winex11` | the same windows, drawn without a compositing manager and above every program | a black frame around Office, visible over the other apps |
| `dwrite` | letters fitted to the pixel grid, with the size cut to whole pixels and at whole pixels | steps in the curves of the letters, uneven spacing |
| `d2d1` | no antialiasing for shapes and large text; strokes did not follow cubic curves; arcs were straight lines | jagged shapes, lines and slide titles; curves drawn as straight lines |
| `d2d1` | pictures drawn much smaller skipped pixels | rough photos and icons |
| `win32u` | menus drawn with old ClearType (new option `SmoothText`) | color fringes in the letters of menus and boxes |
| `win32u` | "are windows animated?" (`SPI_GETANIMATION`) was always answered with no; in Windows the default is yes | no animations in Excel ([below](#animations-in-excel-since-soda-office365-r5)) |
| `dwrite` | the colors of a glyph were not found in fonts that list them out of order, like the icon fonts of Office | half of the icons without color, border icons without their dotted lines ([below](#icons-with-all-their-colors-since-soda-office365-r6)) |
| `uiautomationcore` | an accessibility event could be added twice to its list, and raising it never came to an end | PowerPoint froze for good when the list *Monitor* of the slide show was opened |
| `winex11` | a new full-screen window with the *maximized* style did not tell its position | the presenter view jumped from its monitor to the one with the pointer |
| `winex11`, `ntdll`, `kernelbase`, `d2d1`, `win32u`, `dwrite` | nine defects, most of them fixed first in the newer official Soda | freezes and crashes while opening, a dark strip around maximized windows, missing characters ([below](#fixes-from-the-newer-official-soda-since-soda-office365-r8)) |
| `win32u`, `winex11` | two monitors were reported as "only the internal screen", and programs were not told when one was plugged in or out | PowerPoint did not see the external display as such ([below](#powerpoint-on-two-monitors-since-soda-office365-r7)) |

### Smooth letters and shapes

Coverage is computed on the CPU, as text already was, so it does not depend on the GPU's multisampling. Horizontal and vertical edges keep the
old, sharp way. Glyph bitmaps are now cached when the scale is not 100% (before, never), and the triangles of a shape are only made when something needs
them. To compare with the old look, open an app with `WINE_D2D_NO_AA=1` and `WINE_DWRITE_GRID_FIT=1` in the environment.

### Word checks its fonts faster, since `soda-office365-r11`

Microsoft's catalog of cloud fonts has 1,483 files. Each time Word opens it looks for all of them in the folder of the fonts already downloaded, one by one, before its window appears. Excel does the same
without making anyone wait, and PowerPoint does not do it. For each file Wine opened the folder, listed it and closed it: 4 requests to its server and more than 40 system calls. Now the attributes of
the file are enough, after checking that its name on the disk is the same one, including upper and lower case: 0.097 → 0.008 ms each, on ARM64 without Office. On the tablet, inside Word, that part
of the opening went from 1.1 s to 0.4–0.7 s; what is left is the work of Office's own virtual file system.

### PowerPoint opens in half the time, since `soda-office365-r10`

Measured on the tablet on 2 January 2027, from the click to the main window of PowerPoint: **9.4 → 4.8 s** (average of four openings before and three after).

Screens of 256 colors have a palette that the programs share, and a window that receives the focus may change it. Windows asks the window (`WM_QUERYNEWPALETTE`) and tells the others
(`WM_PALETTEISCHANGING`) only on such a screen. Wine did it on all of them, and waited up to 2 seconds for each window. PowerPoint answers "yes" to the question, and two of its own windows do not
answer while it opens: 4 seconds with the processor idle. Word and Excel never had this wait.

The three apps gain something more in the same version: Direct2D in Wine compiled its own six shaders in each program, 0.4 to 0.5 s of the main thread. Now they are in the DLL, already compiled.

### Fixes from the newer official Soda, since `soda-office365-r8`

This fork starts from the official Soda 39. In December 2026 the official one was at 43, and what matters to version 2108 was brought from it, thanks to the Bottles developers:

| Where | What was wrong | What it changes |
|---|---|---|
| `kernelbase` | a registry notification kept an address of a function that had already returned | Word crashing at some openings ([the cause](11-office-internals.md#the-crash-guard-versiondll)) |
| `winex11` | a window update waited for a thread that was waiting for it | a freeze while opening |
| `ntdll` | a new program connected to a server that was closing | Office not opening right after everything was closed |
| `d2d1` | joining two shapes was not implemented | the official Soda had Excel closing with a formula that refers to other cells |
| `win32u` | the hidden frame of maximized windows was drawn | a dark strip around maximized windows, and the pointer some pixels away from the place it showed |
| `dwrite` | the non-breaking hyphen, and font families that are incomplete | missing characters |
| `winex11` | every program had the same window class | the programs of the [`wine` command](#other-windows-programs-the-wine-command) are apart in the taskbar |
| `ntdll` | valid security descriptors were refused | the installer of Office created its private registry empty. Only an installation made with this Soda gains from it |

One more was found here while testing them: a maximized window that its own program restored came back as a normal window that covered the screen. It happens when you open a document
while Word is minimized.

**Licence.** Up to `soda-office365-r7`, this Soda had a piece of the official Soda 39 that told Office that its licence was always in a grace period. The official one removed it, and so did
this one. Office gets its licence only from the Microsoft 365 account that signs in: *File → Account* shows it. If it says that the product is not licensed, sign in again
there; without a subscription, Office only opens documents to read, as on Windows.

### PowerPoint on two monitors, since `soda-office365-r7`

With the [second monitor of Termux:X11](02b-termux-x11-no-pinch.md#second-monitor), the slides fill the external display and the presenter view stays on the tablet
([how to use it](10-install-office.md#present-on-an-external-display)). Three defects of Wine were in the way:

- **The freeze.** Wine runs a small program (`tabtip.exe`) that listens to which control has the focus, to show an on-screen keyboard. Each window of PowerPoint is told about it. The
  main one does not take part in such events and the list of monitors does; Wine then added the same event a second time to a linked list, the entry pointed to itself, and the next change
  of focus went around in it forever.
- **The jump.** Wine left the position out of the hints of maximized windows. Xfwm4 therefore placed the new window at the monitor with the pointer, made it full screen there, and Wine
  moved PowerPoint's window along.
- **The answers.** `QueryDisplayConfig` always said that only the internal screen was in use. With *Automatic*, PowerPoint then asks Windows to extend the desktop, which Wine does not do.
  Also, a monitor plugged in while nothing was open, but the wineserver was still running, was not noticed.

### Icons with all their colors, since `soda-office365-r6`

About half of the colored icons of the ribbon and the menus came out in a single color (*Increase Indent*, *Delete* cells, the eraser…), and the border icons had a few loose
dots where dotted lines should be. Office keeps these icons in fonts with colors (`OFFSYM*.TTF`), and Wine looked for the colors of a glyph as if the font listed them in
order, as the format asks. These fonts do not: in the regular one, 2,745 of the 5,520 colored icons were not found, and Office then draws a simpler icon in the color of the
text. Now, when the quick search finds nothing, `dwrite` looks at the whole list: all of them are found.

### Animations in Excel, since `soda-office365-r5`

In Word and PowerPoint the ribbon slides and fades when you change tab or open File. In Excel it changed at once, even with *Provide feedback with animation*
ticked. The GPU and the speed had nothing to do with it: Excel asks Windows, when it starts, whether windows are animated (`SPI_GETANIMATION`), and turns all its
own animations off if they are not. Word does not ask. Wine always answered no. Measured on the author's tablet on 25 December 2026:

| frames drawn in Excel | answer "no" (before) | answer "yes" | Word, to compare |
|---|---|---|---|
| change of tab | 4 to 5 | 39 | 38 to 39 |
| opening File | 9 | 54 | 77 |

Soda now reads the answer from `MinAnimate` in `HKCU\Control Panel\Desktop\WindowMetrics`, which is on when it is missing, as in Windows. To have Excel without
animations, untick its own option, or set that value (text) to `0`.

## Faster, since `soda-office365-r4`

Measured on the author's tablet on 25 December 2026, in one run that alternated the two versions (24 pages and 30 letters in each opening; the averages of two openings per version):

| | Word | Excel | PowerPoint |
|---|---|---|---|
| a page appears after the key | 72 → 51 ms | 78 → 52 ms | 308 → 230 ms |
| opening, until the window is calm | 18.0 → 14.4 s | 11.5 → 9.6 s | 16.0 → 14.9 s |
| processor time to open | 18.7 → 13.6 s | 10.4 → 7.4 s | 12.8 → 9.8 s |
| a typed letter appears | 42 → 34 ms | | |

The looks and the animations are the same: nothing was turned off. The time was going to work that nobody needed:

| Where | What was slow | How much |
|---|---|---|
| `dwrite` | each glyph measured or drawn made a new size of the font, and FreeType ran the font's own programs again | 39% of Word's interface thread when the ribbon changes, 26% when scrolling; 33% of Excel's for the ribbon |
| `wined3d`, `wineserver` | the interface thread waited for the GPU each time a shared picture changed hands (`IDXGIKeyedMutex`) | 32% of Word's interface thread and about half of PowerPoint's when scrolling |
| `win32u`, `wineserver` | `GetWindow()` asked the server each time | 38% of Excel's interface thread when scrolling |
| `ntdll` | the DLLs of version 2108 export native functions with an older sequence of instructions, which Wine did not know: each call went through the x64 emulator | 138 ns instead of 2 |
| FEX | native code that calls x64 code never looked in the first block cache, and took a global lock | 135 ns instead of 15 |

Turning on Mesa's own thread as well (`GALLIUM_THREAD=1`) changed nothing in the same run, so it stays off.

### Going back

An update keeps an older Soda to go back to: `soda-office365-r10`, the one before the newest, or else an older one that you had. With Office closed:

```sh
office365 soda previous     # the older one
office365 soda newest       # the newest again (`office365 install` and `adjust` also return to it)
```

After an update, and in `office365 clean`, you are asked about the Sodas that were replaced: Enter deletes the ones not needed any more and keeps the one above. They can always be
downloaded again: [`soda-office365-r10`](https://github.com/inaciopestana/soda_arm64/releases/tag/soda-office365-r10), [`soda-office365-r9`](https://github.com/inaciopestana/soda_arm64/releases/tag/soda-office365-r9), [`soda-office365-r8`](https://github.com/inaciopestana/soda_arm64/releases/tag/soda-office365-r8), [`soda-office365-r7`](https://github.com/inaciopestana/soda_arm64/releases/tag/soda-office365-r7), and [`soda-office365-r3`](https://github.com/inaciopestana/soda_arm64/releases/tag/soda-office365-r3), from
before the work on speed.

The first opening after a change of Soda takes about a minute more: Wine brings its Windows folder up to date, and shows a small window meanwhile.

## Two copies of `windows.ui.dll`

`windows.ui.dll` draws the window of newer versions of Office in layers. Version 2108 draws its own window with Direct3D instead (its log says `AirSpaceWinCompIsEnabled=false`), so
this library matters little to it. The runner carries two versions:

- its own `windows.ui.dll`, the newest, with parallel drawing and the scrolling/animation fixes made for version **2105**;
- `share/office365/windows.ui.2108.dll`, from the earlier build `d41f80e`, kept for reference.

The installer registers the second one inside the Office prefix, **but it is not the one that runs**. Checked on 2026-12-25: Wine chooses its own
libraries by the name written inside the file, and both say `windows.ui.dll`, so the runner's copy is always loaded. For the same reason
`office365 composition new` and `office365 composition 2108` give the same result. What version 2108 has been used and approved with is therefore the
runner's `windows.ui.dll`, with `WINE_UI_SERIAL=1`.

## Build it yourself

GitHub Actions, in a fork of the fork (free on public repositories; the published build took about 30 minutes). When you fork, untick the option that copies only the
default branch: the code is in the branch `link-records-39-geometries`.

```sh
gh workflow run build-soda.yml --ref link-records-39-geometries -f architecture=aarch64            # complete runner
```

Extract the runner from the run's artifact, copy `windows.ui.2108.dll` from the published zip to its `share/office365/` folder, and use it with
`office365 install --runner FOLDER`.

The single zip, with its tests and the release, is made by a second command. It works only in the author's fork, because it takes `windows.ui.2108.dll` from the
build that produced it there:

```sh
gh workflow run build-soda.yml --ref link-records-39-geometries -f architecture=office-bundle \
  -f bundle_run_id=<run of the first command> -f bundle_tag=soda-office365-rN
```

`office-bundle` installs the zip on an ARM64 machine and checks the Office fixes before publishing: the empty-string and `WsReadChars` cases, the
file dialog in a local folder and in a simulated cloud folder, the same with the window of the desktop, the answer about window animations, the colors of a font that lists its glyphs out of order, a focus event
in a program with two windows, the registry notification, joined shapes, a program opened while the server closes, no licence made up, and the loading of the second `windows.ui`. The checks of the fixes fail on the earlier runners, so they do detect the defects. GitHub deletes the artifact with `windows.ui.2108.dll` in March 2027; after that, the file has to be taken from
the release.

## Other Windows programs: the `wine` command

In the desktop's terminal, `wine program.exe` uses this same Soda, and so do `winecfg`, `wineboot` and `wineserver`. It is [`scripts/chroot/wine-soda`](../scripts/chroot/wine-soda), placed in
`/usr/local/bin` by the `integration` step; it follows the updates of Soda by itself.

- **Folder:** `~/.wine`, or the one in `WINEPREFIX`. The folder of Office (`~/.wine-office365`) is refused, so nothing done here can disturb Office.
- **First time in each folder:** it gets the scale of the desktop (150% by default), dark colours, smooth letters in menus and links that open in Chrome. Documents of Linux are not associated with
  Windows programs. After that the folder is yours: what you change in `winecfg` stays.
- **Look again:** `WINE_LOOK=dark wine` or `WINE_LOOK=light wine` (with `WINEPREFIX=...` before it for another folder). A program that mixes its own colours with the ones of Windows can come out
  hard to read in the dark look; the light one solves it.
- **Open and Save:** the file window of Ubuntu, as in Office ([11](11-office-internals.md#the-window-that-opens-and-saves-files)). The one of Wine for a single program: `WINE_FILE_DIALOG= wine program.exe`.
- Wine's messages are off. To see them: `WINEDEBUG=fixme-all wine program.exe`. Another runner: `WINE_RUNNER=/folder`.

Tested with Soda `soda-office365-r7` on a clean Ubuntu 26.04 ARM64: new and existing folders, winecfg, Notepad, WordPad, Registry Editor and Task Manager. Each program of yours is a test of its own.
