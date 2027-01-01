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

The sound of the other device comes out of this one, through the [PulseAudio of Termux](06-storage-and-audio.md#audio-termux-pulseaudio); `--no-audio` leaves it there. Android 10 and older do not send
their sound, and scrcpy then shows only the picture. Sound was not tried yet with a real device.

## Samsung DeX, without an adapter

Some Galaxy phones show DeX, Samsung's desktop, only on a monitor connected with an HDMI adapter, or on a PC. Here the DeX **of the phone** opens in this device, over the Wi-Fi, in full screen and with its
keyboard and mouse. The phone goes on working by itself.

It needs, in the phone: **Android 10 with One UI 2.5**, **root** (KernelSU or Magisk, with *Shell* allowed), and the debugging over the network, as above. It was made and tried with a Galaxy S9 (SM-G9600). In
any other version it refuses to go on, because the calls it makes may have other numbers there.

![The window of Samsung DeX, with two saved phones](img/samsung-dex.png)

Open **Applications → Accessories → Samsung DeX**:

- type the address of the phone and click **Open DeX**; or
- click **+** to save a phone with a name. After that, one click on its name opens DeX. The pencil changes it, and the bin takes it off the list.

**F11** leaves and enters full screen (also left Alt+F). Closing the window of DeX closes DeX in the phone.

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
samsung-dex S9 --windowed                # not in full screen
samsung-dex S9 --size=2560x1600/213      # sharper, with things as big as in 1920x1200; more work for both devices
samsung-dex S9 --size=screen             # the size of the screen where it runs
samsung-dex S9 --report                  # writes samsung-dex-report.zip in Download, to find out what went wrong
```

The default is 1920x1200, 16:10 like the tablet. The screen *Display resolution* in the settings of DeX has no effect here. Changing the *Screen zoom* there, with DeX open, takes it back to
1920x1080: use the number after the `/` instead (160 is the usual one; larger makes things bigger).

| It says | What to do |
|---|---|
| `The phone did not answer` | see whether it is on the same Wi-Fi and whether its debugging is still on: `adb tcpip 5555` is lost when the phone restarts |
| `look at the screen of the phone` | it is asking whether it allows the debugging |
| `The phone does not give root to adb` | allow *Shell* in KernelSU or Magisk |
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
| [`scrcpy/`](../scrcpy/README.md) | the scrcpy package, with a correction of a few lines: it accepts the GPU of a chroot, which has no `/dev/dri` |
| [`scripts/chroot/scrcpy-launch`](../scripts/chroot/scrcpy-launch) | the command `scrcpy` (and `scrcpy-va`, the same one): turns the decoder on for scrcpy only, sends the sound to PulseAudio, and leaves out the device where it runs, which `adb` may also see, as `emulator-5554` |

| [`scripts/chroot/samsung-dex`](../scripts/chroot/samsung-dex) | Samsung DeX. The phone can send DeX to a PC ("DeX for PC"), by Wi-Fi Display: it waits for the PC, asks some questions and makes the screen of DeX. The program answers them, throws the video of that connection away and shows the screen with scrcpy. Nothing is installed in the phone: one setting changes for a few seconds while DeX opens, so that the phone does not draw a second pointer, and goes back |

The variables of Termux:VA are not set for the whole desktop. [Its guide](https://github.com/lfdevs/termux-va/blob/main/doc/user-guide.md) warns that old
frames flash back in Chromium under Termux:X11, so Chrome stays as it was.
