# XFCE configuration of the author's tablet

Reproduces the XFCE setup of the author's Galaxy Tab S9 (2560x1600, **150% scaling = Xft DPI 144**).
It was **generated from a text dump** of `xfconf-query -lv` plus the Docklike `.rc` file (taken 2026-12-23), so the
value *types* in the XML (`int`/`uint`/`bool`/`string`) are inferred, not copied from the original files.
If a setting does not take effect, replace these files with the originals from
`~/.config/xfce4/xfconf/xfce-perchannel-xml/` (see `docs/04-desktop-xfce-termux-x11.md`).

| File | What it holds |
|---|---|
| `xsettings.xml` | DPI 144 (150%), `WindowScalingFactor` 1, cursor size 34, theme `Adwaita-dark`, icons `Papirus`, fonts Sans/Monospace 10 |
| `xfce4-panel.xml` | one panel at the bottom, 49 px, 100% wide, locked: applications menu → Docklike → expanding separator → system tray → clock (`%d/%m/%Y`) |
| `docklike-4.rc` | Docklike: pinned `google-chrome` and `thunar`, icon size 47, indicator style 1 |
| `xfwm4.xml` | theme `Default-xhdpi`, buttons `O|SHMC`, windows centered, compositor **off**, 1 workspace |
| `thunar.xml` | compact view, hidden files shown, 32 px side-pane icons |

Apply with `su -c "sh ~/ubuntu-chroot.sh xfce-config"` (desktop must be stopped; backups are kept as `*.bak-<date>`).
The DPI is selectable there (96/120/144/168/192 = 100%…200%); panel and Docklike sizes were tuned for 144 and are not rescaled.

Not versioned on purpose: wallpaper path (`monitorbuiltin`), window sizes, the `zapfast` autostart and its tray entry
(the tray `known-items` list is kept only because the author's panel has it).
