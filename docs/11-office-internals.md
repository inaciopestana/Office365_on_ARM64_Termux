# 11 — How the Office part works, and why each piece exists

Read this if something breaks or if you want to adapt it. The guide for using it is [10](10-install-office.md).

## Opening an app

```text
menu / file  →  open.sh / open-file.sh  one app at a time (lock), errors in a window
             →  begin.sh                environment; if an app is already open, opens the new one beside it;
                                        uses the Wine that is waiting, if there is one (below)
             →  watchdog.py             reads the files beforehand, records, reopens after a crash while opening;
                                        when the app closes, downloads the cloud fonts once (10, step 4)
             →  launch.sh               sign-in bridge, then Wine
desktop opens, or
the last app closes  →  ready.sh        leaves a new Wine waiting for the next app
```

`open-file.sh` gives Office the Windows path of the file (`Z:\…`), or, for a file of the [OneDrive folder](13-onedrive.md#word-excel-and-powerpoint), its address in the cloud.
All of them are in `~/.local/share/office365/launcher` and read `~/.config/office365/environment.sh`. Logs are in `~/.cache/office365`.

| Variable set by `begin.sh` | Why |
|---|---|
| `IDENTITY_MSA_TICKET=1` | turns on the personal-account part of the bridge |
| `GALLIUM_THREAD=0`, `WINE_UI_SERIAL=1` | avoid the black window ([05](05-gpu-mesa-kgsl.md)) |
| `RES_OPTIONS=single-request-reopen timeout:1 attempts:4` | name lookups took 10 s in the Android network; now 0.4 s for 10 addresses |
| `OFFICE365_NAMES`, and `LD_PRELOAD` in `launch.sh` | an address of Microsoft that answers: [the first opening](#the-first-opening) |
| `SteamAppId=office365-winword` (or `-excel`, `-powerpnt`) | Soda comes from Valve's Wine, which gives every window the class `steam_proton`: the taskbar showed a gear and mixed the three apps. With this the class is `steam_app_office365-winword`, the one in the launchers' `StartupWMClass`. It has nothing to do with Steam |
| `WINE_FILE_DIALOG=…/data/file-dialog` | *Open* and *Save As* are [a window of Ubuntu](#the-window-that-opens-and-saves-files) |
| `LC_ALL`, `LANG` | the Windows side takes its language and formats from here |

### Wine waiting for the next app

Before an app shows anything, Wine has to start its server, its services, Office's own service (Click-to-Run) and the sign-in bridge. `ready.sh` does that beforehand: 8 seconds after the desktop
opens, and 6 seconds after the last app closes. The click then only has to open the app. On the author's tablet, from the click:

| | main window without it | with it, on the morning of 2 January 2027 | with the service asked too and [`soda-office365-r11`](09-soda.md), that afternoon |
|---|---|---|---|
| Word | 9.1 s | 5.8 s | **5.3 s** |
| Excel | 7.4 s | 5.3 s | **4.0 s** |
| PowerPoint | 11.1 s | 8.9 s | **3.5 s** |

The first two columns are the average of two openings, the last one is a single opening, with the tablet slower than in the morning.

The rest is the app itself. While it waits it takes about 360 MB of memory, which Android gets back when Ubuntu is closed. `office365 ready off` turns it off, `office365 ready on` turns it on again.

- Wine ends its services 3 seconds after the last program. `data/ready.exe` ([source](../office/source/README.md#readyexe-and-askexe-keep-wine-and-the-service-of-office-waiting)) is a program without a window that starts the services and then does nothing but be there.
- The first app that opens in a Wine asks the service of Office about the installation, and waits more than a second while the service reads the description of the whole Office. Right after `ready.exe`,
  `data/ask.exe` asks the same question and ends; the app then gets its answer at once. The service only answers to programs that are in the folder of Office, so a copy of `ask.exe` is there,
  `office365-ask.exe`: the only file of this project among the ones of Office.
- After each use the Wine that was waiting is replaced by a new one, so an app never starts in a Wine that has been through a long session. Another app opened in those 6 seconds uses the one that is there.
- `ready-state.sh` decides whether the one waiting is good: same Soda, language, screen and monitors, and its server and its bridge alive. Otherwise, and after a crash while opening, the app opens as it did
  before, with everything new.
- It does nothing while an app is open, while `office365` is installing or adjusting, with less than 1 GB of memory free, or after `office365 stop` (until the next app, or the next time the desktop opens).

### Office settings

`launcher/settings.py` is only a window: each option is a command of `office365.py` ([list](10-install-office.md#daily-use)), and what it shows is what is in use, whoever changed it. The choices are kept in
`~/.config/office365` and in the registry of the prefix, and `office365 adjust` respects them. An option of the registry waits for an app that is opening, or for the Wine that is being prepared, and makes them wait
for it (`menu.lock`).

## Signing in

Office does not talk to Microsoft by itself for this. It asks Windows' account manager (WAM). In Soda, that part of Wine
passes the request through a Unix socket (`SODA_IDENTITY_BRIDGE_SOCKET`) to the **identity bridge**, a small Python program written for
Bottles, which opens the browser and keeps the account in the keyring. Without the bridge, Office 365 (ARM64 hybrid, version 2108) cannot sign in at all.

```text
Word → WAM (Wine) → socket → bridge → Chrome → login.live.com
                                 └→ keyring          └→ ms-appx-web://… → office365-signin-callback → bridge
```

This repository runs the bridge **without Bottles**: two of its files plus three tiny stand-ins. Changes made to it, all
needed on the tablet ([diff](../office/bridge/identity-office365.diff)):

| Change | Why |
|---|---|
| tickets for the old client `00000000480728C5` (`t=…`), always on the `consumers` endpoint | Version 2108 asks for the legacy kind of ticket, not the new tokens |
| the licence request receives a personal-account ticket | otherwise the server answered with an empty list of entitlements |
| vault without backslashes, checked after writing, and a second copy | the account vanished from a password-less vault ([08](08-keyring.md)) |
| an unreadable entry no longer hides the others | one bad entry signed everybody out |
| queue of 128 requests instead of 4 | Word sends many at once; the refused ones became a warning triangle |
| the browser is opened only through `chrome-launch` | another route breaks Chrome's own keys ([07](07-chrome-and-claude.md)) |

The bridge serves one prefix at a time and identifies the account by the prefix's path (SHA-256): **moving the prefix to another folder means
signing in again.**

## Adjustments inside the prefix

| Adjustment | Why |
|---|---|
| `offreg.dll`, `msxml6.dll` from Microsoft, the `ClickToRunSvc` service | the Click-to-Run installer stops with 30117-47 or 30088-45 without them |
| `mshtml` with Wine Gecko | Office's **Sign in** button shows a web page inside Office |
| CLSID `{12F0008F-2113-482A-80B3-FD5E91C12313}` → `WXPNSE.DLL` | Office's extension for cloud folders. The installation leaves it unregistered under Wine, and saving to OneDrive was cancelled without a message |
| 12 `Windows.UI.*` classes → `windows.ui.2108.dll` | registered, but Wine loads the runner's own copy ([09](09-soda.md)) |
| font *Office Symbols ARM64*, replacing *Segoe UI Symbol* | the check mark of the AutoSave button (U+E10B) was a square. The font is a subset of DejaVu Sans with that mark drawn by us |
| `SmoothText` in `HKCU\Software\Wine\Fonts` | menus and boxes are drawn with GDI: smooth letters without the color fringes of old ClearType, like the rest of Office ([09](09-soda.md#smooth-letters-and-shapes)) |
| Segoe UI copied from Office's cloud fonts to `Windows/Fonts` | menus only know the fonts of Windows. With another one, the letters go down and their lower part is cut. It is copied by itself, inside this prefix, when the cloud fonts are ready |
| `version.dll` for the three apps | guard against a rare crash while opening, below |
| `Enable SDL` = 0, `DisableInput` = 1 and `DisableHidraw` = 1 in the service `winebus` | Wine looked for game controllers many times per second, all the time, also while it only waits (`office365 controllers on` goes back to that) |
| `LogPixels`, `PreferredEditingLanguage`, `WineBrowser` | scale, language, links in the right Chrome |
| `AppsUseLightTheme`, `SystemUsesLightTheme`, written before each opening (`launcher/theme.py`) | Office asks Windows whether it is dark, and Wine does not know the theme of the desktop: without them it answers light. The theme is the one chosen in XFCE, judged by the background colour in its file or, if it is not there, by its name; in other desktops, the setting `color-scheme` comes first |
| `ExperimentConfigs`, `ExperimentEcs`, `ExperimentTas` removed before each opening; when another app is already open, only the lists of the app being opened | Office downloads a list of experiments that turned menu animations off from the second opening on. Word, Excel and PowerPoint each have their own list |

### The first opening

Before anything else, Office asks `officeclient.microsoft.com` for a list with the addresses of Microsoft's services, among them the sign-in page, and keeps it in
`WebServiceCache`. Without that list the *Sign in* button does nothing, or says to try again later.

**The name sometimes leads to a server that does not answer.** On 2026-12-24, on the author's network, it alternated between `52.110.9.x`, which connected in 0.02 s every time, and
`52.109.108.83`, which never answered: not to Word, not to Ubuntu outside Wine, and not to a machine at GitHub in the United States either. When Word gets the second one it waits
30 s, gives up and asks again half a minute later, with the same luck. That is why the first clean installations only signed in on a later try. Neither Wine nor Office is at
fault, and nothing in Wine's certificate checks (0.1 s) or in the desktop session matters.

What the launcher does about it, at every opening:

1. `launcher/names.py` asks this Ubuntu and each of its name servers for the address, connects to the answers and takes the first one that proves, with its certificate, that it is
   Microsoft's. It takes about 0.1 s, in the background, and asks again if none answers.
2. `data/names.so` (source in `office/source/names`), loaded with `LD_PRELOAD` only in the Office processes, gives that address to Office for this one name, for 15 minutes. All other
   names, and this one if no address was found, go to the system as always.

At the end of the installation Word also opens once by itself, to store the list, and closes. To see what your network says:
`python3 ~/.local/share/office365/launcher/names.py --show`. Word's own log shows the failure as `Failed to load config service`
(`sh scripts/termux/install-report.sh --sign-in` collects those lines).

### Icons of the files

`doc`, `docx`, `xls`, `xlsx`, `ppt` and `pptx` (and the macro, template and slide show variants) have in Ubuntu the icons that Windows shows:

- They come out of the installed Office: `wordicon.exe`, `xlicons.exe` and `pptico.exe`. Office's registry says which picture of each file belongs to each type
  (`Word.Document.12\DefaultIcon` = `wordicon.exe,13`, for example). Nothing of Microsoft is in this repository.
- `~/.local/share/mime/packages/office365-icons.xml` gives each file type an icon name of our own (`office365-file-docx`…), and the pictures go to
  `~/.local/share/icons`. The desktop looks in its icon theme first, and only then in the common folder, so every installed theme gets links to them there:
  Papirus, Adwaita and the others keep their own files, and changing the theme does not lose the icons.
- An empty file (0 bytes) keeps the blank icon: Linux looks at the size before the name.
- `office365 adjust` does it again, for example after installing another icon theme.

### The window that opens and saves files

*Browse*, *Save As*, *Insert picture* and the like open the file window of Ubuntu (GTK), the one that the programs of XFCE use, with the bookmarks of the file manager,
in the place of the one of Wine. The file manager itself cannot do this: Thunar has no way to choose a file for another program.

```text
Word → comdlg32.dll (modified Soda) ⇄ data/file-dialog, a window of GTK over the one of Word
                                        └→ onedrive-folder cloud | url: the address of a folder or document in the cloud
```

- Wine still does everything else: types of files, extensions, *Tools* and the other buttons that Office adds, the answer to Office. Only the window is another one.
- A Word, Excel or PowerPoint document in the [OneDrive folder](13-onedrive.md#word-excel-and-powerpoint) is opened from the cloud and saved there; pictures, PDFs and everything else go through the folder.
- Wine's own conversion from a path of Ubuntu to one of Windows fails inside Office (error 87), probably because Office replaces the functions that open files. That is why it is made on the Linux side
  (`comdlg32.so`); without that, only files of the cloud could be chosen.
- If the program is missing, fails or cannot show a folder (one of SharePoint, for example), Wine shows its own window, as before. Older programs that add their own pieces to the window get
  the one of Wine too.
- `office365 file-window wine` goes back to Wine's window, `office365 file-window ubuntu` to this one. The [`wine` command](09-soda.md#other-windows-programs-the-wine-command) follows the same choice.
- The size, the order and the columns that you choose stay in `~/.config/glib-2.0/settings/keyfile`.
- `FILE_DIALOG_LOG=/path/of/a/file` notes the time of each step, without names of files.

Source: [`office/source/file-dialog`](../office/source/README.md#file-dialog-the-window-that-opens-and-saves-files); the lines that the two exchange are at the top of the C file.

### The crash guard (`version.dll`)

Now and then Word crashed while opening, always at `AppVIsvSubsystems64.dll+0xC5574`: the register `rbx`, which had to hold an address on the
stack, came back as zero from a call. It is not specific to the tablet: on clean ARM64 machines at GitHub, with no GPU, the guard had to act
3 times in 9 openings, and no app closed.

**The cause**, found on 27 December 2026 by reading the code of both sides: to watch a registry key, `RegNotifyChangeKeyValue` of Wine gave the system the address of a status record in its own
stack, which stops being valid when the function returns. Wine never writes there. Office does: its virtualization layer intercepts these calls, keeps the address, and writes 16 bytes in it when the key is
closed. By then that place of the stack belongs to another function, and the saved `rbx` was in it. The official Soda 41 gives an address that is always valid, and so does this one [since
`soda-office365-r8`](09-soda.md#fixes-from-the-newer-official-soda-since-soda-office365-r8). The guard stays until enough openings show that it has nothing left to do: `office365 status` counts the times that it acted.

The guard is a
small DLL of ours that forwards everything to the real one and, when that exact instruction fails and the surrounding bytes are
the expected ones, puts the right value back. It changes no file of Office. The installer runs a simulation first (200 failures in a
row) and leaves it off if the simulation fails. Source: [`office/source/guard/`](../office/source/guard/).

## Version 2108: what the number is, and why this one

**The number.** *2108* is the version of Microsoft 365 of August 2021 (year 21, month 08), not an edition such as Office 2019 or 2021. The build used here is **16.0.14326.20348**, published on
[7 September 2021](https://learn.microsoft.com/en-us/officeupdates/monthly-channel-archived). The account and the subscription are the same as in any other version.

**ARM64 hybrid.** Microsoft [announced](https://insider.office.com/blog/64-bit-office-for-windows-on-arm) native ARM64 Office for Windows 11 in June 2021, in a beta of version 2106. It is made with *ARM64EC*: a
program counts as x64, so that x64 add-ins and the parts that were not converted still work in it, but its own code is native ARM64. In version 2108, the programs themselves and their
largest libraries (`EXCEL.EXE`, `MSO.DLL`, `WWLIB.DLL`) were seen running natively on the tablet. FEX only translates the x64 parts that remain ([09](09-soda.md)).

**One of the first, and the first that was nearly complete.** Click-to-Run downloads the x64 files and, on ARM64, one more file with the ARM64 parts. The size of that file on Microsoft's server
(Current Channel, seen on 2026-12-27) shows how the conversion went:

| Version | 2104 | 2105 | 2106 | 2107 | **2108** | 2109 | 2110 |
|---|---|---|---|---|---|---|---|
| ARM64 parts, compressed | 27 MB | 131 MB | 248 MB | 317 MB | **353 MB** | 361 MB | 359 MB |

It grew each month until 2108 and then almost stopped. (That is what the sizes suggest; Microsoft does not say so.)

**What was tried here:**

| Version | Result on this tablet |
|---|---|
| 2002, only x64 | stuck in the App-V layer, no window |
| 2105, Word itself still x64 | works; needed more fixes for scrolling |
| **2108 (16.0.14326.20348), hybrid** | **works, with the best performance of all** |
| 2402, hybrid | sign-in window needs a component missing in Wine; crashes |
| 2610 (current at the time), hybrid | opens and edits; slower, crashed when opening OneDrive files |

Being newer, or having more ARM64 code, did not make the later ones faster here.

## Known limits

- Not explained: one black window with the GPU idle ([05](05-gpu-mesa-kgsl.md)).
- Shadows are accepted but not drawn.
- Real-time co-authoring, add-ins, macros, printing and embedded video were not tested.
- Excel and PowerPoint had far less use than Word.
