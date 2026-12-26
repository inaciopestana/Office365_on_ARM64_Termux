# 06 — Shared storage and audio

## Android storage inside the chroot

On every `start`/`desktop` (the `bind_storage` function of `ubuntu-chroot.sh`):

- **Internal:** looks for the first source that really lists files among `$SDCARD_SRC`, `/storage/emulated/0`,
  `/mnt/pass_through/0/emulated/0` and `/data/media/0` (it depends on `su`'s mount namespace) and bind-mounts it at
  `/mnt/sdcard` (with `nosuid,nodev` on that bind only).
- **SD card / USB (if present):** removable volumes that Android **has already mounted** (`/storage/<UUID>` or
  `/mnt/media_rw/<UUID>`) are bound at `/mnt/ext/<UUID>`.
- Inside the chroot the groups `aid_media_rw` (1023) and `aid_sdcard_rw` (1015) are created, the user joins them
  and the shortcuts `~/sdcard` and `~/ext` appear.
- Thunar's side pane gets two bookmarks when the desktop opens: **Internal SDCard** (`~/sdcard`) and **External SDCard** (`~/ext/<UUID>`, only with a card in; a
  second volume becomes *External SDCard 2*). The `<UUID>` is different on every card, so the bookmark follows the card that is in. You can rename or delete them: a deleted one
  does not come back. **OneDrive** is there too, unless you left it out of the installation ([13](13-onedrive.md)).
- To turn off: `BIND_SDCARD=0` / `BIND_EXTSD=0` (`su -c "BIND_EXTSD=0 sh ~/ubuntu-chroot.sh desktop"`).

Caveats: storage is `noexec`; exFAT has no permissions or *symlinks*; a card inserted **after** needs another
`start`; run `start stop` **before ejecting** the card.
*(Tested with simulations; on the author's device it was requested and delivered, with no detailed test record.)*

## Audio (Termux PulseAudio)

`chroot-audio` (called by `start`, except for `stop|status|perf`) starts, if not already running:

```sh
pulseaudio --start --exit-idle-time=-1 \
  --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1" \
  --load="module-sles-sink"
```

In the chroot, the client must point to `127.0.0.1`. `desktop-install` installs `libpulse0` and `pulseaudio-utils`, and `start` writes this line to
`/etc/pulse/client.conf.d/10-termux.conf`, unless a `default-server` is already set in `/etc/pulse`:

```ini
default-server = 127.0.0.1
```

On the author's tablet (checked on 2026-12-23) the same line is in `/etc/pulse/client.conf`. The chroot does not run a PulseAudio server of its
own; `pactl info` must show `Server String: 127.0.0.1` and `Default Sink: OpenSL_ES_sink`. Office and Chrome use `libpulse0` directly.

Other programs look for PipeWire or for a sound card through ALSA, and neither exists in the chroot. The `integration` step of `ubuntu-chroot.sh` (part of the installation and of the updates
since 26 December 2026) takes care of them:

- **ALSA** (ZapFast and many others): installs `libasound2-plugins` and writes `/etc/asound.conf`, which makes PulseAudio the default device. Without it, ZapFast says `Cannot open the
  audio device: The requested audio device is not available`. An `/etc/asound.conf` of your own is left alone.
- **Audacious** tries its PipeWire output first and stops there (`Error opening output stream`). A `dpkg-divert` keeps that one plugin out of its folder, also when you install Audacious
  later, so it takes PulseAudio. To undo: `sudo dpkg-divert --rename --remove /usr/lib/aarch64-linux-gnu/audacious/Output/pipewire.so`.

Tested on a clean Ubuntu 26.04 ARM64 with a PulseAudio like Termux's: Audacious was heard there, and the sound library of ZapFast, which gave that same message before, opened the device.

**Microphone (untested):** would need `module-sles-source` in `chroot-audio`, the **Termux:API** app and the microphone permission.
