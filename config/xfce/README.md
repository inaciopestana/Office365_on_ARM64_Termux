# XFCE configuration of the author's tablet

Reproduces the XFCE setup of the author's Galaxy Tab S9 (2560x1600, 11 inches, **150% scaling = Xft DPI 144**). On another screen, choose another scale in the installation (item 4), or `XFCE_DPI=96`, `120`, `168` or `192`.
These are the **original files** from `~/.config/xfce4/xfconf/xfce-perchannel-xml/` (sent by the author on 2026-12-23 and 24), copied as they are,
plus the Docklike `.rc` file. Properties of type `empty` in `xsettings.xml` mean "XFCE default" and are kept as they are.

| File | What it holds |
|---|---|
| `xsettings.xml` | DPI 144 (150%), `WindowScalingFactor` 1, cursor size 34, theme `Adwaita-dark`, icons `Papirus`; everything else left at XFCE defaults |
| `xfce4-panel.xml` | one panel at the bottom, 49 px, 100% wide, locked: applications menu → Docklike → expanding separator → system tray → clock (`%d/%m/%Y`). The second monitor gets a copy of it when the desktop opens ([docs/02b](../../docs/02b-termux-x11-no-pinch.md#wallpaper-panel-and-icons-there)) |
| `docklike-4.rc` | Docklike: pinned `google-chrome` and `thunar`, icon size 47, indicator style 1. Thunar gets the icon of the home folder (`user-blue-home`) through a copy of its launcher in `~/.local/share/applications`, the same as Docklike's *Edit launcher* |
| `xfwm4.xml` | theme `Default-xhdpi`, buttons `O\|SHMC`, windows centered, compositor **off**, 1 workspace |
| `xfce4-desktop.xml` | wallpaper: Ubuntu 26.04's *Resolute Raccoon* (dimmed), from the package `ubuntu-wallpapers-resolute`; the image is not in this repository. The second monitor follows it |
| `pointers.xml`, `keyboards.xml` | pointer acceleration 1.7 for Termux:X11's mouse; Num Lock on |
| `thunar.xml` | compact view, hidden files not shown (`Ctrl+H` shows them; the author's had them shown until 26 December 2026), 32 px side-pane icons |

Apply with `su -c "sh ~/ubuntu-chroot.sh xfce-config"` (desktop must be stopped; backups are kept as `*.bak-<date>`).
The DPI is selectable there (96/120/144/168/192 = 100%…200%); panel and Docklike sizes were tuned for 144 and are not rescaled.

The installation command applies it by default. Not versioned on purpose: the `zapfast` autostart (the tray `known-items` list still mentions it because
the author's panel does). `thunar.xml` also carries the author's last window size.
