# Audacious settings

Copied to `~/.config/audacious` when the installation adds Audacious, only if that folder does not exist yet. They are the author's, without the position of his window:

| File | What it sets |
|---|---|
| `config` | opening files adds them to the current playlist (`clear_playlist` and `open_to_temporary` off); closing the window leaves the music playing, with the icon in the tray, and a song opened from the file manager starts there too, without the window (`close_to_tray`); no popup with the song when the pointer is over that icon (`disable_popup`) |
| `plugin-registry` | the plugin *Status Icon* on, which is the icon in the tray and its [play/pause button](../../docs/04-desktop-xfce-termux-x11.md#audacious-in-the-tray). Audacious finds the other plugins by itself, with their own defaults |

To close Audacious for good: *Quit*, in the menu of the icon or in *File*.
