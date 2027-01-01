# 04 — XFCE desktop with Termux:X11

## Usage

```sh
start                 # desktop (starts PulseAudio, Termux:X11 and XFCE)
WAKE=1 start          # keeps the Termux wake-lock while the desktop runs
start start           # only the command line of Ubuntu, with your user
start run apt update  # root in the chroot
start root            # root shell
start stop            # closes and unmounts everything (logging out of XFCE already does it)
```

To leave: log out of XFCE, or `Ctrl+C` in Termux. Then the X server stops, Ubuntu's programs are closed (they get up to 15 s to finish by themselves) and **everything is unmounted**, so nothing
stays mounted by accident. If another Termux session is using Ubuntu, it stays mounted and the script says so. `KEEP_MOUNTED=1 start` never unmounts.

## What `desktop` does on every run

1. Mounts the chroot (idempotent), rewrites `/usr/local/bin/start-desktop` (script changes take effect without reinstalling), cleans leftovers of the previous session.
2. Installs `x11-xkb-utils` and `gnome-themes-extra` if missing.
3. Starts the `sudo` bridge ([03](03-chroot-ubuntu-2604.md)).
4. Starts the Termux:X11 server as root and opens the app, and tells it the scale of the desktop if it is not 150%, for [external displays](02b-termux-x11-no-pinch.md#the-size-of-things-there).
5. Opens XFCE as the chroot user, after preparing the [wallpaper and the panel of the second monitor](02b-termux-x11-no-pinch.md#wallpaper-panel-and-icons-there).

## `start-desktop` defaults

- UI in **English** (`en_US.UTF-8`), keyboard **pt_BR ABNT2** by default (see below; reapplied by autostart), **Adwaita-dark** theme (applied once, then it is yours; see [light or dark](#light-or-dark)).
- **xfwm4 compositor OFF** (with Zink/Turnip on Termux:X11 it tends to give a white screen; apps still use the GPU). To turn it on: `touch ~/.comp`.
- Who draws is chosen by itself ([05](05-gpu-mesa-kgsl.md#which-gpus)), and the line `graphics:` that `start` shows in Termux says who it is. `touch ~/.nogpu` → always the processor (llvmpipe), no KGSL.
- With an Adreno GPU: `MESA_LOADER_DRIVER_OVERRIDE=kgsl`, `TU_DEBUG=noconform`; Vulkan with `VK_LOADER_DRIVERS_DISABLE='*lvp*'` (hides llvmpipe so Wine/DXVK use Turnip).
- `perf`: the `performance` governor is **opt-in** (`touch /data/local/ubuntu/perf` or `start perf on`).
  Nothing has to be set in Android for the desktop to use the whole CPU and GPU. Measured on the author's tablet on 2026-12-26, with the desktop in use: its programs run in the group of the
  app in front (`top-app`, all 8 cores), a one-core calculation took the same time there as in that group (0.39 s; 1.6 to 4 s in the group of background apps), the three groups of cores
  reached their hardware maximum (2.0, 2.8 and 3.36 GHz), and the GPU is allowed up to its maximum (719 MHz). It was a light, short test: heat after a long heavy load was not measured.
- XFCE does not ask what to do with a new display: Termux:X11 puts it at the right of the main one ([02b](02b-termux-x11-no-pinch.md#second-monitor)). A choice made in *Settings → Display → Advanced* is kept.
- Desktop output goes to `~/.desktop.log` **without** the harmless `glXGetMscRateOML` and `XFree86-VidModeExtension` warnings
  (Chrome/Electron dumped them endlessly into the Termux terminal).

## Light or dark

Choose the theme in *Settings → Appearance*: **Adwaita-dark** (the default) or **Adwaita**, which is light. Everything goes along:

- Thunar and the other GTK programs change at once, also the ones already open. The panel stays dark, because it has a switch of its own: *right click → Panel → Panel Preferences → Appearance → Dark mode*;
- programs that "follow the system", such as Claude, look at `org.gnome.desktop.interface color-scheme`, which XFCE does not change. `tab-theme`, a small script that runs in the session, changes it
  when you choose a light or a dark theme. If you change it by hand, your value stays until you choose another theme;
- Office looks at the theme each time you open an app ([10](10-install-office.md#good-to-know)).

`gtk-application-prefer-dark-theme` in `~/.config/gtk-3.0/settings.ini` is `0` also with the dark theme, and that is on purpose: programs read it only when they open, and with `1` a light Adwaita
is drawn dark. Adwaita-dark is dark by itself and looks the same with both. Installations from before 31 December 2026, which had `1`, are changed once.
Programs without this function, such as VLC (Qt 5), stay as they are.

## Keyboard layout (default pt_BR ABNT2)

`start-desktop` reads `~/.config/tab-chroot/kbd` (one line: `model layout [variant]`) and applies it with `setxkbmap` now and
again from the autostart entry `~/.config/autostart/keyboard.desktop` (older `abnt2.desktop` and `teclado.desktop` are removed). With no file it
uses `abnt2 br`. Change it with a menu:

```sh
su -c "sh ~/ubuntu-chroot.sh keyboard"            # interactive menu
su -c "KB=us-intl sh ~/ubuntu-chroot.sh keyboard" # or by name
```
Choices: `br` (ABNT2, default), `us`, `us-intl`, `pt`, `es`, `de`, `fr`, `it`, `gb`, or any `"model layout [variant]"` accepted by
`setxkbmap` (e.g. `"pc105 se"`). The value is validated (letters, digits, `-`, `_` and spaces only). It takes effect the next
time the desktop starts. The Termux:X11 side must be set up too ([02b](02b-termux-x11-no-pinch.md): *Prefer scancodes* on).

## Optional apps: `ubuntu-chroot.sh apps`

`desktop-install` offers it at the end; or run it any time (the chroot must have XFCE installed):

```sh
su -c "sh ~/ubuntu-chroot.sh apps"                          # numbered menu; Enter = install ALL (default)
su -c "APPS=chrome,claude sh ~/ubuntu-chroot.sh apps"       # no questions; APPS=all|none|list
```
It only installs what is **not already installed** (checked with `dpkg`), through `apt` with `--no-install-recommends`.

| id | What | Packages / source |
|---|---|---|
| `glmark2` | OpenGL/GLES benchmark | `glmark2-x11` and `glmark2-es2-x11` (whichever this Ubuntu has; falls back to `glmark2`) |
| `screenshooter` | XFCE screenshooter **+ shortcut** | `xfce4-screenshooter`; adds **Shift+Super+S → `xfce4-screenshooter -r -c`** ([dialog](img/xfce-shortcut-screenshooter.jpg)) |
| `mousepad` | text editor | `mousepad` |
| `taskmanager` | XFCE task manager | `xfce4-taskmanager` |
| `thunar` | file manager + volumes/network | `thunar thunar-volman thunar-archive-plugin gvfs gvfs-backends` (network: `smb://`, `sftp://` via Ctrl+L) |
| `docklike` | dock-style taskbar plugin | `xfce4-docklike-plugin` |
| `fileroller` | archives | `file-roller` |
| `papirus` | icon theme used by the author's panel | `papirus-icon-theme` |
| `chrome` | native arm64 Google Chrome | official `.deb` ([07](07-chrome-and-claude.md)) |
| `claude` | Claude Desktop for Linux (beta) | official apt repository ([07](07-chrome-and-claude.md)) |
| `xclip` | copies what a command prints to the clipboard | `xclip` |
| `zapfast` | [ZapFast](https://zapfast.rocks), an unofficial native WhatsApp client | its signed apt repository ([07](07-chrome-and-claude.md#zapfast-whatsapp)) |
| `audacious` | Audacious, a music player, with a [play/pause button in the tray](#audacious-in-the-tray) | `audacious` |
| `7zip` | 7-Zip, with RAR: `7z` in the terminal, and File Roller uses it for 7z and zip files. File Roller opens common RAR files by itself; one with a password, or an old "solid" one, only with `7z x file.rar` | `7zip 7zip-rar` |
| `pdfcraft` | [PdfCraft](https://github.com/storytold/pdfcraft): reads, comments, edits, signs and joins PDFs | its signed apt repository ([07](07-chrome-and-claude.md#pdfcraft)) |
| `r` | R, set to install its packages already compiled | the signed apt repository of CRAN ([07](07-chrome-and-claude.md#r-and-rstudio)) |
| `rstudio` | RStudio, the newest stable version for ARM64; brings R | the makers' `.deb`, SHA-256 checked ([07](07-chrome-and-claude.md#r-and-rstudio)) |
| `inkscape` | Inkscape, for drawings and SVG files, with [text and icons at the same scale, 160% on the tablet](#the-scale-of-inkscape) | `inkscape` and the Python packages that its extensions use |
| `scrcpy` | scrcpy, which shows and controls another Android device, with [the video decoded by the chip](14-scrcpy.md) on Adreno GPUs; and [Samsung DeX](14-scrcpy.md#samsung-dex-without-an-adapter), which shows the DeX of a Galaxy, or its screen, with it | the `.deb` of [`scrcpy/`](../scrcpy/README.md), SHA-256 checked, and Ubuntu's `adb`, `zenity`, `python3-gi` and `gir1.2-gtk-3.0` |
| `onedrive` | OneDrive as a folder and a bookmark in Thunar, on demand ([13](13-onedrive.md)); you sign in when you first open it | rclone's own `.deb` (SHA-256 checked) and `scripts/chroot/onedrive-folder` |

`papirus` and `docklike` are in the list because the author's panel uses them ([config/xfce](../config/xfce/README.md)); deselect
them if you do not want that look. The shortcut is applied **once** by an autostart script (`tab-session-init`) inside the session
(it needs the XFCE settings daemon), only if the screenshooter is installed, and it is not re-added if you delete it later.
Some keyboard-shortcut details of xfce4-settings (whether a custom entry is honoured without the `override` flag) were not
verified on the device. `glmark2` quick test: `glmark2-es2 --off-screen` or just `glmark2` inside the desktop.

## Audacious in the tray

With the plugin *Status Icon* on (*Services → Plugins → General*), Audacious has an icon in the tray. Here it has the same size as the ones of other programs, and beside it there is a
button that plays or pauses with one click and shows which of the two it does. Audacious already had this in its icon: the middle button of the mouse pauses, the wheel changes the volume, and the
right button opens a menu.

When the installation adds Audacious, it brings [the author's settings](../config/audacious/README.md): this icon on, and the window closes to the tray while the music goes on. If you already have
settings of your own, they are not touched.

A song opened from the file manager plays with the window hidden, only the icon and the button in the tray; one click on the icon shows it. Audacious opened from the menu shows its window. To have the
window with every song, turn off *Close to the system tray* in the settings of *Status Icon*. If the panel has no tray, the window appears by itself after a few seconds.

It is a small library that is loaded only into Audacious ([`scripts/chroot/audacious-tray/`](../scripts/chroot/audacious-tray/audacious-tray.c), with its source), through
`/usr/local/bin/audacious`. It is for the GTK interface, the one that Ubuntu's package opens.

## The scale of Inkscape

The 150% of the desktop is only the size of the text: GTK 3 enlarges the rest of a program only by whole numbers. So Inkscape came with text at 150% and icons at 100%, and its own settings
(*Edit → Preferences → Interface → Toolbars*) enlarge only the ones of the toolbars. Here all of it follows one number: text, tools, menus, panels, tabs, status bar and check boxes. By default:

- **160% on the tablet**, a bit more than the 150% of the desktop. With another scale of the desktop, the same proportion;
- on an [external display](02b-termux-x11-no-pinch.md#the-size-of-things-there), the scale of the desktop, which there looks like **100%**.

It is chosen when Inkscape opens: with two monitors, by the one where the pointer is, since XFCE opens windows there. A window that you then drag to the other monitor keeps its scale until you open Inkscape again.
To set one number for every case, in a terminal of the desktop, and then open Inkscape again:

```sh
inkscape-scale 125     # 50 to 300; without a number it shows the current one
inkscape-scale auto    # the default again
inkscape-scale off     # as Inkscape comes
```

100% is the size without any scale (96 DPI), as in XFCE's settings. Inkscape's settings still work, on top of this.

`/usr/local/bin/inkscape` ([`inkscape-launch`](../scripts/chroot/inkscape-launch)) sets the size of the text and loads a small library only into Inkscape
([`scripts/chroot/inkscape-scale/`](../scripts/chroot/inkscape-scale/inkscape-scale.c), with its source), which enlarges the icons. No file of Inkscape is changed.

## Files that Windows creates, hidden in Thunar

Windows leaves pictures and system files in the folders, marked as hidden: `AlbumArt_{...}_Large.jpg`, `AlbumArtSmall.jpg`, `Folder.jpg`, `Thumbs.db`, `desktop.ini`. That mark does not reach Linux,
so OneDrive and memory cards show them all. Thunar treats them as hidden files here, in every folder: **`Ctrl+H` shows them**, together with the files that begin with a dot. Nothing is
renamed, deleted or uploaded, and the windows with which other programs open files still show them.

It is a small library that is loaded only into Thunar ([`scripts/chroot/thunar-hidden/`](../scripts/chroot/thunar-hidden/thunar-hidden.c), with its source), through `/usr/local/bin/thunar`; the
`integration` step installs it. To change the names, copy `/usr/local/share/tab-chroot/thunar-hidden.list` to `~/.config/tab-chroot/`, edit the copy and run `thunar -q`.

## Icons in the title bars

Some programs, such as RStudio and Inkscape, do not give an icon to their windows. XFCE's window manager then takes the one of the icon theme, and when the theme only has it larger, XFCE cuts it instead of making
it smaller: the title bar showed the upper left corner of the icon. A small library loaded only into the window manager ([`scripts/chroot/xfwm4-icons/`](../scripts/chroot/xfwm4-icons/xfwm4-icons.c), with its source),
through `/usr/local/bin/xfwm4`, asks for the icon with the right size. The `integration` step installs it.

## The author's XFCE layout: `ubuntu-chroot.sh xfce-config`

Applied by default by the [installation command](../README.md#installation) (`LOOK=plain` leaves it out). Copies the XFCE configuration of the author's tablet from [`config/xfce/`](../config/xfce/README.md) (bottom panel with
Docklike, system tray and a `dd/mm/yyyy` clock; **150% scaling = Xft DPI 144**; dark theme with Papirus icons; windows centered;
compositor off; Thunar in compact view; Ubuntu 26.04's *Resolute Raccoon* wallpaper, from the package `ubuntu-wallpapers-resolute`).
It also installs what the look needs: Docklike, Papirus, `gnome-themes-extra` and the wallpapers. Close the desktop first (`su -c "sh ~/ubuntu-chroot.sh stop"`): XFCE
rewrites its settings on exit. Backups are kept as `*.bak-<date>`. DPI is selectable: `XFCE_DPI=96|120|144|168|192`
(100–200%). The XML files are the author's originals ([`config/xfce`](../config/xfce/README.md)).

## Tips (answered during development; **results not confirmed on the device**)

- **Centered windows** (xfwm4's default puts big windows in a corner):
  `xfconf-query -c xfwm4 -p /general/placement_mode -n -t string -s center` and
  `xfconf-query -c xfwm4 -p /general/placement_ratio -n -t int -s 100`; a known xfconf bug reverts this on boot
  (reapply through autostart). Apps that set their own position (Chrome) may ignore it.
- **Network volumes in Thunar:** the `thunar` item of the apps menu installs `gvfs gvfs-backends`; connect with `Ctrl+L` →
  `smb://server/share` or `sftp://...`. The network browse list is probably empty without `avahi`; `gvfs-fuse`
  does not work: it needs the setuid `fusermount3`, which Samsung kills. The [OneDrive folder](13-onedrive.md#how-it-works-here) goes around it.
- **Camera:** practically not possible (it would need the `v4l2loopback` kernel module); use Android's own app/Chrome.
- **Logout:** the `can't open /proc/PID/cmdline` noise was fixed by reversing the order of the redirections.
