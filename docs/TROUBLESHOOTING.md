# Troubleshooting

| Symptom | Cause / what to do |
|---|---|
| `su: not found` / `su -c id` does not show uid 0 | No root: redo [step 0](01-temporary-root-dfroot.md) (it disappears on every reboot) and authorize Termux in KernelSU |
| `ERRO: precisa ser root` ("must be root") | Run through `su -c "sh ~/ubuntu-chroot.sh …"` or use `start` |
| `ln: cannot create symbolic link … dev/fd/fd` | It was from the 2nd run; fixed with `ln -sfn` in the current script |
| `sudo` prints "Killed" | Samsung DEFEX kills *setuid*. Use the bridge's `sudo` (desktop open) or `start run <cmd>` |
| `sudo: a ponte nao esta ativa` (bridge not active) | The bridge only exists with the desktop open through `start`. Outside it: `start run <cmd>` |
| X server does not start | See `/data/local/ubuntu/x11.log`; the script tries `setenforce 0` if SELinux is *Enforcing* |
| White screen on the desktop | xfwm4 compositor (off by default; do not create `~/.comp`) |
| Empty screen on the 2nd desktop launch | The script cleans `~/.ICEauthority` and `~/.cache/sessions`; run `start` again |
| `Owner of /tmp/.ICE-unix should be set to root` | Handled in `do_mount` (root owner + sticky). Appeared in old logs |
| `can't open /proc/PID/cmdline` when leaving XFCE | Harmless; fixed (order `2>/dev/null < file`) |
| `MESA-LOADER: failed to retrieve device information`, `AT-SPI`, `ConsoleKit`, `No GPG agent`, `pm-is-supported`, `Glycin running without sandbox` | Warnings that appeared on every one of the author's desktop starts, with the desktop working normally |
| Termux terminal fills with `glXGetMscRateOML`/`XFree86-VidModeExtension` | Filtered by `start-desktop` (log in `~/.desktop.log`) |
| `apt upgrade` broke the GPU | The KGSL Mesa is on *hold*; if it was released, reinstall the tarball ([05](05-gpu-mesa-kgsl.md)) |
| SD card does not show up in `/mnt/ext` | Only what Android already mounted before `start` is bound; `start stop` and `start` again |
| Lost everything after a reboot | Root and the mounts disappear; the rootfs stays in `/data/local/ubuntu`. Redo root and run `start` |
| I want to start over | `su -c "sh ~/ubuntu-chroot.sh purge"` (refuses if mounts exist; type SIM) and redo `install` |
