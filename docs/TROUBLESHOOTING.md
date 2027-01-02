# Troubleshooting

| Symptom | Cause / what to do |
|---|---|
| `429 Too Many Requests`, or `The repository … is not signed`, in `pkg` | The mirror drawn by Termux refused the connection. The [installation command](../README.md#installation) selects the main mirror by itself; or choose one with `termux-change-repo` |
| `CANNOT LINK EXECUTABLE "git": library "libcrypto.so…" not found` in Termux | New package on top of old libraries: a freshly installed Termux has to be updated first. The [installation command](../README.md#installation) does it; or run `pkg upgrade` |
| `su: not found` / `su -c id` does not show uid 0 | No root: see [step 0](01-temporary-root-dfroot.md) (a temporary one disappears on every reboot) and authorize Termux in the root manager |
| `this needs a 64-bit ARM device and the 64-bit Termux` | Install the Termux file that ends in `arm64-v8a.apk`. A 32-bit processor does not run any of this |
| `the kernel of this device uses memory pages of 16 KB` | Office cannot run on it ([why](DEVICE.md#other-devices)); the desktop can: `OFFICE_APPS=none` before the command |
| Everything is slow; `glxinfo -B` shows `llvmpipe` | The processor is drawing: this GPU is not an Adreno 6xx, 7xx or 8xx ([05](05-gpu-mesa-kgsl.md#which-gpus)). If it is one: delete `~/.nogpu` if it is there, and see what `su -c "sh ~/ubuntu-chroot.sh check"` says in `graphics:` |
| With an Adreno other than the author's: windows that stay black, or programs that close when they draw | Try the processor: `touch ~/.nogpu` in Ubuntu, then log out and `start`. If that solves it, the driver does not work well with that GPU: `MESA=latest` installs a newer one, and please [report the model](DEVICE.md#other-devices) |
| `ERROR: must be root` | Run through `su -c "sh ~/ubuntu-chroot.sh …"` or use `start` |
| `ln: cannot create symbolic link … dev/fd/fd` | It was from the 2nd run; fixed with `ln -sfn` in the current script |
| `sudo` prints "Killed" | Samsung's DEFEX kills *setuid*. Use the bridge's `sudo` (desktop open) or `start run <cmd>` |
| `sudo: bridge not available` or `sudo: the bridge is not active` | The bridge only exists with the desktop open through `start`. Outside it: `start run <cmd>` |
| X server does not start | See `/data/local/ubuntu/x11.log`; the script tries `setenforce 0` if SELinux is *Enforcing* |
| White screen on the desktop | xfwm4 compositor (off by default; do not create `~/.comp`) |
| Empty screen on the 2nd desktop launch | The script cleans `~/.ICEauthority` and `~/.cache/sessions`; run `start` again |
| `Owner of /tmp/.ICE-unix should be set to root` | Handled in `do_mount` (root owner + sticky). Appeared in old logs |
| `can't open /proc/PID/cmdline` when leaving XFCE | Harmless; fixed (order `2>/dev/null < file`) |
| `MESA-LOADER: failed to retrieve device information`, `AT-SPI`, `ConsoleKit`, `No GPG agent`, `pm-is-supported`, `Glycin running without sandbox` | Warnings that appeared on every one of the author's desktop starts, with the desktop working normally |
| Termux terminal fills with `glXGetMscRateOML`/`XFree86-VidModeExtension` | Filtered by `start-desktop` (log in `~/.desktop.log`) |
| `apt upgrade` broke the GPU | The KGSL Mesa is on *hold*; if it was released, reinstall the tarball ([05](05-gpu-mesa-kgsl.md)) |
| No sound | `pactl info` in the desktop's terminal must show `Server String: 127.0.0.1`; if it does not connect, run `chroot-audio` in Termux ([06](06-storage-and-audio.md)) |
| ZapFast: `Cannot open the audio device`; Audacious: `Error opening output stream`; but Chrome has sound | scripts from before 26 December 2026: close the desktop and run the installation command again, or `su -c "sh ~/ubuntu-chroot.sh integration"` after updating the scripts ([06](06-storage-and-audio.md)) |
| Thunar shows `AlbumArt_{...}.jpg`, `Thumbs.db`, `desktop.ini` | "Show Hidden Files" is on: `Ctrl+H` ([04](04-desktop-xfce-termux-x11.md)) |
| Claude opens in white, with the theme set to follow the system | the desktop did not say that it is dark: update the scripts and open the desktop again, or in its terminal: `gsettings set org.gnome.desktop.interface color-scheme prefer-dark` (it changes at once) |
| RStudio: `A JavaScript error occurred in the main process`, `write EFAULT` | it was opened without the correction: open it from the menu or with `rstudio`, not with `/usr/lib/rstudio/rstudio`. Installed by hand: run the installation command again, or `su -c "APPS=rstudio sh ~/ubuntu-chroot.sh apps"` in Termux ([07](07-chrome-and-claude.md#r-and-rstudio)) |
| Inkscape: icons too small or too large | `inkscape-scale 140` (or another number; the default is 160 on the tablet) in a terminal of the desktop, and open it again ([04](04-desktop-xfce-termux-x11.md#the-scale-of-inkscape)) |
| scrcpy: `Video decoding: software` on an Adreno GPU, or it shows the device where it runs | see [14](14-scrcpy.md#is-the-chip-decoding). `/usr/bin/scrcpy` is the one without our command: use `scrcpy` |
| Samsung DeX does not open | its window says why; see [14](14-scrcpy.md#samsung-dex-without-an-adapter). The whole conversation with the phone is in `~/.cache/tab-chroot/samsung-dex.log` |
| A light theme was chosen, but some programs stay dark | scripts from before 31 December 2026: close the desktop and run the installation command again ([04](04-desktop-xfce-termux-x11.md#light-or-dark)) |
| ZapFast: `Could not save the archive key in the OS keyring` | nobody answered the keyring's password window: click *Try again* and answer it (it may stay blank, see [08](08-keyring.md)) |
| `download failed` for the official Termux:X11 | upstream may have renamed the nightly APK again: see its [release page](https://github.com/termux/termux-x11/releases/tag/nightly), or choose *no_pinch*, which needs no download |
| SD card does not show up in `/mnt/ext` | Only what Android already mounted before `start` is bound; `start stop` and `start` again |
| `another terminal is using Ubuntu, so it stays mounted` after logging out | Close that terminal and run `start stop` |
| Lost everything after a reboot | Root and the mounts disappear; the rootfs stays in `/data/local/ubuntu`. Redo root and run `start` |
| I want to start over | `su -c "sh ~/ubuntu-chroot.sh purge"` (refuses if mounts exist; type YES) and redo `install` |

## External display

How it works: [02b](02b-termux-x11-no-pinch.md#second-monitor). The build of Termux:X11 that you have: *Settings → Apps → Termux:X11*, the letters and digits in the middle of the version.

| Symptom | Cause / what to do |
|---|---|
| Nothing opens on an external display | Termux:X11 older than 26 December 2026 (the one of the day before only worked with the display connected before `start`), or the official one: [update it](02b-termux-x11-no-pinch.md#install-automatic-the-install-script-asks). With the current one, turn *Preferences → Output → Use external display as a second monitor* off and on |
| The desktop on the external display does not fill it | it has the size of that window: maximize it there ([02b](02b-termux-x11-no-pinch.md#second-monitor)) |
| Everything too large on the TV or monitor, no wallpaper or panel there, or the icons of the desktop on it | the app and the scripts are from before 31 December 2026: with the desktop closed, [update the scripts](12-stage-by-stage.md#update-or-add-an-office-app-later) and [the app](02b-termux-x11-no-pinch.md#install-automatic-the-install-script-asks). Size and panel can be changed ([02b](02b-termux-x11-no-pinch.md#the-size-of-things-there)) |
| With two monitors, a strip under a maximized Word, Excel or PowerPoint on the second one, or their status bar cut or behind the panel | scripts from before the evening of 31 December 2026: with the desktop closed, [update](12-stage-by-stage.md#update-or-add-an-office-app-later) ([02b](02b-termux-x11-no-pinch.md#wallpaper-panel-and-icons-there)) |
| Letters on the external display less sharp than on the tablet | [update the app](02b-termux-x11-no-pinch.md#install-automatic-the-install-script-asks): the builds before `cee45fc` drew them softer. What else can be done: [02b](02b-termux-x11-no-pinch.md#the-size-of-things-there) |
| The slides open on the tablet and the presenter view on the external display | in PowerPoint, *Slide Show → Monitor* is set to the main monitor: choose *Automatic* ([10](10-install-office.md#present-on-an-external-display)) |
| PowerPoint freezes when you open the list *Monitor*, or the slides and the presenter view appear on the same screen | a Soda older than `soda-office365-r7`: [update](12-stage-by-stage.md#only-soda-and-the-scripts-of-office) |

## Office

Start with `office365 status`. Logs: `~/.cache/office365` (`install.log`, `menu-*.log`, `bridge.log`, `fonts.log`). Do not publish them without looking: file
names can appear.

| Symptom | Cause / what to do |
|---|---|
| `STOP: missing packages` | in Termux: `su -c "sh ~/ubuntu-chroot.sh office"` |
| `PermissionError: … .local/share/office365`, or `STOP: these folders do not belong to your user` | the apps menu of an earlier version left `~/.local` owned by root. In a terminal of the desktop: `sudo chown "$USER": ~/.local ~/.local/share ~/.config`, and run the installation again. Current scripts create the folders with the right owner |
| Office installer stops | run `office365 install` again. `30117-47` = `offreg.dll`, `30088-45` = `msxml6` (see `install.log`) |
| `STOP: could not download the installer` | download the Office Deployment Tool in Chrome and run `office365 install --odt ~/Downloads/officedeploymenttool_….exe` |
| *Sign in* does nothing in Word, or says to try again later | Office had not received the list of Microsoft's addresses: the server it was sent to does not answer ([why](11-office-internals.md#the-first-opening)). Update the scripts ([12](12-stage-by-stage.md#update-or-add-an-office-app-later)), which now look for one that answers. `python3 ~/.local/share/office365/launcher/names.py --show` shows which ones do; if none does, check the network |
| Warning triangle on the account | close the apps, `office365 account`, open Word again |
| Sign-in finishes in Chrome but nothing happens | Chrome must be allowed to open the `xdg-open` link; check `xdg-mime query default x-scheme-handler/ms-appx-web` → `office365-signin-callback.desktop` |
| "This account does not have Office" | the account has no Microsoft 365 subscription, or the app was not opened through the launcher |
| "OneDrive – Personal" missing, or folders inaccessible | an unmodified Soda is in use: `office365 status` must show the runner of [09](09-soda.md) |
| Black window, nothing responds | [05](05-gpu-mesa-kgsl.md): open only through the menu or `office365`, which set `GALLIUM_THREAD=0` and `WINE_UI_SERIAL=1`. Then `office365 stop` |
| Something got worse in Office after an update | close Office and run `office365 soda previous`: it goes back to the Soda of before ([09](09-soda.md#going-back)). `office365 soda newest` returns |
| `explorer.exe`, `OfficeClickToRun.exe` and others are running with no app open | it is Wine, [waiting for the next app](11-office-internals.md#wine-waiting-for-the-next-app), so that it opens sooner. `office365 ready off` turns it off |
| Word closes while opening | the launcher tries again up to 3 times. If it always happens, look at `~/.cache/office365/crash-*.log` |
| Menu animations gone | the app was opened without the launcher; close everything and open it from the menu |
| Office says that the product is not licensed | sign in again in *File → Account*. Office needs a Microsoft 365 subscription; since `soda-office365-r8` nothing here covers for a missing one ([09](09-soda.md#fixes-from-the-newer-official-soda-since-soda-office365-r8)) |
| Office is white and the desktop is dark, or the other way round | *File → Account → Office Theme* has to be *Use system setting*. Close all the apps and open again; if it stays, the scripts are from before 31 December 2026: [update](12-stage-by-stage.md#only-soda-and-the-scripts-of-office). `python3 ~/.local/share/office365/launcher/theme.py` says what was seen |
| *Browse* and *Save As* show the old window of Wine, in place of the one of Ubuntu | a Soda older than `soda-office365-r9`, or scripts from before 1 January 2027: [update](12-stage-by-stage.md#only-soda-and-the-scripts-of-office). In a folder of SharePoint or of another account that is normal. To choose: `office365 file-window ubuntu` or `wine` ([11](11-office-internals.md#the-window-that-opens-and-saves-files)) |
| PowerPoint stands still for some 4 seconds with its first window, each time it opens | a Soda older than `soda-office365-r10`: [update](12-stage-by-stage.md#only-soda-and-the-scripts-of-office) |
| Dark strip around maximized windows, or the pointer a few pixels away from what it clicks | a Soda older than `soda-office365-r8`: [update](12-stage-by-stage.md#only-soda-and-the-scripts-of-office) |
| Only a corner of the icon in the title bar of RStudio, Inkscape and other programs | the scripts are from before 31 December 2026: [update](12-stage-by-stage.md#update-or-add-an-office-app-later) ([04](04-desktop-xfce-termux-x11.md#icons-in-the-title-bars)) |
| Icons of the ribbon without color, or border icons with loose dots | a Soda older than `soda-office365-r6`: [update](12-stage-by-stage.md#update-or-add-an-office-app-later) |
| Animations in Word and PowerPoint, none in Excel | a Soda older than `soda-office365-r5`: update ([12](12-stage-by-stage.md)); or *Provide feedback with animation* is off in Excel's options, under Advanced ([09](09-soda.md#animations-in-excel-since-soda-office365-r5)) |
| A gear instead of the icons of Word, Excel and PowerPoint in the taskbar | the scripts are from before 24 December 2026: [update them](12-stage-by-stage.md#update-or-add-an-office-app-later) and open the app again |
| White slide show in PowerPoint, jagged letters or shapes, a black frame around Office that stays over the other programs | a Soda from before 24 December 2026: [update](12-stage-by-stage.md#update-or-add-an-office-app-later) |
| `doc`, `xls` and `ppt` files without Office's icons | they appear from the next time you open the desktop: log out and run `start`. If they do not, `office365 adjust` and again. An empty file always has the blank icon |
| Lower part of the letters cut in menus | Segoe UI comes with the cloud fonts: `office365 fonts windows`, with the apps closed |
| Square instead of a symbol | `office365 adjust`; for other fonts, `office365 fonts all` |
| Fonts with a cloud were not downloaded | see `fonts.log`; open Word's font list once, close Word, or run `office365 fonts all` ([10](10-install-office.md)) |
| Text too small or too big | `office365 adjust --dpi 120` (96, 120, 144, 168 or 192) |
| Very slow name lookups, OneDrive takes 10 s | the app was opened without the launcher (`RES_OPTIONS`) |

