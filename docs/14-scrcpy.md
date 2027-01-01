# 14 — scrcpy: another Android device in a window

[scrcpy](https://github.com/Genymobile/scrcpy) shows the screen of another Android device and lets you control it with the keyboard and the mouse. The installation brings version 5.2, built for
ARM64. On an **Adreno** GPU the video is decoded **by the chip**, as in any Android app, and not by the processor: [Termux:VA](https://github.com/lfdevs/termux-va) does that, and `start` turns it
on by itself. On any other GPU scrcpy works too, with the processor decoding.

## Use it

The connection is over the network: a chroot has no USB devices. Both devices have to be on the same Wi-Fi. In the **other device**, once:

- **Android 11 or newer:** *Settings → Developer options → Wireless debugging*. Turn it on, tap *Pair device with pairing code* and type, in a terminal of Ubuntu, `adb pair` with the address and the
  port of that window; it asks for the code. The address to connect to afterwards is the other one, on the main page of *Wireless debugging*.
- **Android 10 or older:** connect it to a computer with a USB cable, allow the debugging and run `adb tcpip 5555` there. The address is the IP of the device with `:5555`. It lasts until that device
  restarts.

Then open **Applications → Accessories → scrcpy** and type the address. It is remembered. The first time, the other device asks whether it allows the debugging. If a device is already connected, scrcpy
opens at once; with more than one, it asks which.

In a terminal it is the same `scrcpy` as always, with [its options](https://github.com/Genymobile/scrcpy/tree/v5.2/doc):

```sh
adb connect 192.168.1.20:5555
scrcpy                                   # the only other device that is connected
scrcpy -s 192.168.1.20:5555 --no-audio   # a given one
```

### Keys

Opened from the menu (scrcpy or Samsung DeX), in **full screen** every key goes to the other device: Alt+Tab, Alt+F4, the Windows key, F1 to F12, Ctrl+Alt+Delete... Only **left Alt+F** stays here. It
leaves full screen, and then the keys of the desktop work again and the window can be closed. Alt+F again goes back. In a terminal it is the option `--grab-keyboard`, which only
[the scrcpy of this repository](../scrcpy/README.md) has. Android can still take some keys before Termux:X11 gets them: its option *Intercept system shortcuts* has to be on, as
[the installation leaves it](02b-termux-x11-no-pinch.md).

### Sound

The sound of the other device comes out of this one, through the [PulseAudio of Termux](06-storage-and-audio.md#audio-termux-pulseaudio); `--no-audio` leaves it there. Android 10 and older do not send
their sound, and scrcpy then shows only the picture. Sound was not tried yet with a real device.

## Samsung DeX, without an adapter

DeX, Samsung's desktop, normally needs a monitor. Here the DeX **of the phone** opens in this device, over the Wi-Fi, in full screen and with its keyboard and mouse. The same program can also just mirror the
screen of the phone.

![The list of saved phones, and the choices of one of them](img/samsung-dex.png)

Open **Applications → Accessories → Samsung DeX**:

- type the address of the phone and click **Open DeX**; or
- click **+** to save a phone with a name. After that, one click on its name opens it. The pencil changes it, and the bin takes it off the list. A phone can be there twice, once for DeX and once for its screen.

For each saved phone you choose, there or with the pencil:

| | |
|---|---|
| **Use root in this phone** | off in a new phone. While it is off, what needs root cannot be chosen, and the program never asks the phone for it |
| **A click opens** | *Samsung DeX*, or *The screen of the phone, mirrored*, in a window. Mirroring works with any Android device, without root |
| **DeX opens with** | *Virtual display* or *DeX for PC*, according to the version of the phone (below) |
| **Programs of DeX** | *In floating windows* (the default), which can be moved and resized, or each one filling the screen. Only with the virtual display: DeX for PC always has windows |
| **Screen of the phone** | turns it off while it is open here, as Alt+O does in scrcpy, and on again at the end. Only the panel goes dark: the phone stays awake and unlocked. If DeX freezes in your phone with this, turn the option off |

| DeX opens with | Phone | Root | How it is known to work |
|---|---|---|---|
| **Virtual display** | **One UI 8** (Android 16) or newer | no | DeX opens by itself in a display that scrcpy makes. used by the author with a Galaxy S25 (One UI 8.5), each program in full screen; the floating windows there are new and not confirmed yet. Unlock the phone first: while it is locked, DeX does not let you type. What is open in DeX goes to the phone when you close it |
| **DeX for PC** | **Android 10 with One UI 2.5** | KernelSU or Magisk, with *Shell* allowed | used by the author with a Galaxy S9 (SM-G9600). In another version it refuses to go on, because the calls it makes may have other numbers there |

A phone with One UI 3 to 7 has neither of the two; its screen can be mirrored. An address typed without saving it opens DeX in the way that the version of the phone asks for.

In a phone with *Wireless debugging* (Android 11 or newer), pair it once with this Ubuntu, [as above](#use-it).

**Left Alt+F** leaves and enters full screen; in it, [all the other keys go to the phone](#keys). Closing the window closes DeX in the phone.

**Floating windows in One UI 8.5** (Android 16). In that version the display that scrcpy makes opens every program in full screen. So the phone makes the display itself, with the *simulated displays* of Android's
developer options, marked as HDMI: DeX takes it as a monitor and gives the windows their title bars, [as others found](https://github.com/yongtingzhengcn-web/dex-for-mac/pull/2). It costs one thing: while DeX is open,
the phone shows a small copy of it on its own screen (turn that screen off and it is not seen). The option goes back at the end, also if the connection is lost. In One UI 8.0 and 9 the display of scrcpy has
windows, and nothing of this is needed.

**When the address of the phone changes**, save an [ntfy](https://ntfy.sh) link instead, for example `https://ntfy.sh/your-topic`. The phone publishes its address there, and the newest message that has one is used:
`local=192.168.1.20`, `192.168.1.20:37123` or the message of the app KeepADB. Port 5555 is tried first, and if the phone does not answer, the port in the message. ntfy.sh keeps a message for
12 hours; after that, the last address that worked is tried. To see it work, publish one by hand:

```sh
curl -d "local=192.168.1.20" https://ntfy.sh/your-topic
```

Whoever knows the name of a topic can read it and write in it: choose a long one that nobody would guess. The links stay in `~/.config/tab-chroot/samsung-dex.json`, which only you can read, and nothing but
an address of a local network is taken from a message.

In a terminal:

```sh
samsung-dex 192.168.1.20:5555            # or the name of a saved phone, or an ntfy link
samsung-dex S9 --mirror                  # the screen of the phone, whatever was chosen for it
samsung-dex S9 --windowed                # DeX, but not in full screen
samsung-dex S25 --apps=full              # each program fills the screen; --apps=floating for windows
samsung-dex S25 --screen-off             # with the screen of the phone off
samsung-dex S9 --size=2560x1600/213      # sharper, with things as big as in 1920x1200; more work for both devices
samsung-dex S9 --size=screen             # the size of the screen where it runs
samsung-dex S9 --report                  # writes samsung-dex-report.zip in Download, to find out what went wrong
```

The default is 1920x1200, 16:10 like the tablet. With *DeX for PC*, the screen *Display resolution* in the settings of DeX has no effect. Changing the *Screen zoom* there, with DeX open, takes it back to
1920x1080: use the number after the `/` instead (160 is the usual one; larger makes things bigger).

| It says | What to do |
|---|---|
| `The phone did not answer` | see whether it is on the same Wi-Fi and whether its debugging is still on: `adb tcpip 5555` is lost when the phone restarts |
| `look at the screen of the phone` | it is asking whether it allows the debugging |
| `The phone does not give root to adb` | allow *Shell* in KernelSU or Magisk |
| `it did not accept this device` | pair it once: `adb pair`, with the address and the code that *Wireless debugging* shows |
| `The virtual display opens DeX only with One UI 8`, `DeX for PC works here only with...` | choose the other one with the pencil, or mirror the screen |
| DeX opens, but a monitor appears in the phone without DeX on it | in the phone, *Settings → Connected devices → Samsung DeX*: let it start with an HDMI display |
| a small copy of DeX stays on the screen of the phone | wait half a minute; or, in its developer options, *Simulate secondary displays → None* |
| `DeX is already on in the phone` | close it in the other window, or disconnect the monitor |

## Is the chip decoding?

scrcpy says it in the terminal: `Video decoding: vaapi` is the chip, `Video decoding: software` is the processor. To compare, `scrcpy --hwdec=disabled` always uses the processor.

If it says *software* on an Adreno GPU:

| Look at | What it means |
|---|---|
| `ls /tmp/termux-va` in Ubuntu: no `termux-va.sock` | Termux:VA is not running: type `termux-va-start` in Termux, which shows the reason if it fails |
| there is no such folder | Ubuntu was opened before Termux:VA was installed: log out and `start` |
| `termux-va-start: not found` in Termux | it is not installed: run the [installation command](../README.md#installation) again, or `sh scripts/termux/install-termux-va.sh` in the folder of this repository |

## The pieces

| Piece | What it does |
|---|---|
| [`scripts/termux/install-termux-va.sh`](../scripts/termux/install-termux-va.sh) | installs Termux:VA 0.1.0 in Termux, from the copy in [`termux-va/`](../termux-va/README.md), with the SHA-256 checked. Only on devices with an Adreno GPU |
| [`scripts/termux/chroot-video`](../scripts/termux/chroot-video) | called by `start`: turns Termux:VA on, in the background. One that is already working is used again. It stays on after you log out, waiting; `termux-va-stop` in Termux turns it off |
| `ubuntu-chroot.sh` | shows the folder of Termux:VA to Ubuntu as `/tmp/termux-va`. Its socket is inside |
| the [Mesa](05-gpu-mesa-kgsl.md) of this repository | already has the other half of Termux:VA: the VA-API driver `termuxva` and the library `libtva_drm_shim_wayland.so` |
| [`scrcpy/`](../scrcpy/README.md) | the scrcpy package, with two small changes: it accepts the GPU of a chroot, which has no `/dev/dri`, and it can send every key to the other device |
| [`scripts/chroot/scrcpy-launch`](../scripts/chroot/scrcpy-launch) | the command `scrcpy` (and `scrcpy-va`, the same one): turns the decoder on for scrcpy only, sends the sound to PulseAudio, and leaves out the device where it runs, which `adb` may also see, as `emulator-5554` |

| [`scripts/chroot/samsung-dex`](../scripts/chroot/samsung-dex) | Samsung DeX, and the mirror. *Virtual display* is `scrcpy --new-display`, and from Android 17 on also `--vd-desktop-mode`, without which the programs of DeX do not open; floating windows in One UI 8.5 use `overlay_display_devices` and `scrcpy --display-id`. *DeX for PC*: the phone can send DeX to a PC , by Wi-Fi Display: it waits for the PC, asks some questions and makes the screen of DeX. The program answers them, throws the video of that connection away and shows the screen with scrcpy. Nothing is installed in the phone: one setting changes for a few seconds while DeX opens, so that the phone does not draw a second pointer, and goes back |

The variables of Termux:VA are not set for the whole desktop. [Its guide](https://github.com/lfdevs/termux-va/blob/main/doc/user-guide.md) warns that old
frames flash back in Chromium under Termux:X11, so Chrome stays as it was.
