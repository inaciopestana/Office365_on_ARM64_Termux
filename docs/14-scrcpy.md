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

The variables of Termux:VA are not set for the whole desktop. [Its guide](https://github.com/lfdevs/termux-va/blob/main/doc/user-guide.md) warns that old
frames flash back in Chromium under Termux:X11, so Chrome stays as it was.
