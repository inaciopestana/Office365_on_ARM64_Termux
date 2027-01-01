#!/bin/bash
# Test only: where the sound of SDL 3, the one of scrcpy, goes: as before and with our variable, with and without the PulseAudio of Termux
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq --no-install-recommends "$PWD/scrcpy/scrcpy_5.2_ubuntu26.04_arm64.deb" pulseaudio pulseaudio-utils libpipewire-0.3-0t64 python3 libasound2-plugins >/dev/null 2>&1
dpkg-query -W 'libsdl3-0' 'libpipewire*' pulseaudio; L=$(grep -o 'pulseaudio,dummy' scripts/chroot/scrcpy-launch | head -1); echo "in our command: $L"
mkdir -p /etc/pulse/client.conf.d; echo 'default-server = 127.0.0.1' > /etc/pulse/client.conf.d/10-termux.conf
printf '%s\n' 'pcm.!default { type pulse }' 'ctl.!default { type pulse }' > /etc/asound.conf
cat > /tmp/s.py <<'P'
import ctypes as C, math, struct, subprocess, time
s = C.CDLL("libSDL3.so.0"); s.SDL_GetCurrentAudioDriver.restype = s.SDL_GetError.restype = C.c_char_p
s.SDL_Init.restype = s.SDL_ResumeAudioStreamDevice.restype = s.SDL_PutAudioStreamData.restype = C.c_bool; s.SDL_Init.argtypes = [C.c_uint32]
if not s.SDL_Init(0x10): print("   scrcpy would CLOSE:", s.SDL_GetError()); raise SystemExit
class Spec(C.Structure): _fields_ = [("format", C.c_int), ("channels", C.c_int), ("freq", C.c_int)]
s.SDL_OpenAudioDeviceStream.restype = C.c_void_p; s.SDL_OpenAudioDeviceStream.argtypes = [C.c_uint32, C.POINTER(Spec), C.c_void_p, C.c_void_p]
s.SDL_ResumeAudioStreamDevice.argtypes = [C.c_void_p]; s.SDL_PutAudioStreamData.argtypes = [C.c_void_p, C.c_char_p, C.c_int]
d = s.SDL_GetCurrentAudioDriver(); st = s.SDL_OpenAudioDeviceStream(0xFFFFFFFF, C.byref(Spec(0x8120, 2, 48000)), None, None)
print("   driver:", d, "| device:", "open" if st else s.SDL_GetError())
if st:
    b = b"".join(struct.pack("<ff", *(2 * (0.5 * math.sin(i * 2 * math.pi * 440 / 48000),))) for i in range(48000 * 3)); s.SDL_PutAudioStreamData(st, b, len(b)); s.SDL_ResumeAudioStreamDevice(st); time.sleep(1)
    r = subprocess.run("timeout 1 parec -d null.monitor --format=s16le 2>/dev/null", shell=True, capture_output=True).stdout
    v = struct.unpack("<%dh" % (len(r) // 2), r[:len(r) // 2 * 2]); print("   loudest sample heard by PulseAudio:", max(map(abs, v)) if v else "nothing")
P
chmod 644 /tmp/s.py; run() { echo "-- $1"; shift; su tab -c "env $* timeout 30 python3 /tmp/s.py" 2>&1 | cut -c1-200; }
su tab -c 'PULSE_CLIENTCONFIG=/dev/null pulseaudio --start --exit-idle-time=-1 --load="module-null-sink sink_name=null" --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1"' 2>&1 | tail -2; sleep 2; su tab -c "pactl info" | grep -E "^Server (String|Name)|Default Sink"
run "as before"; run "with our variable" SDL_AUDIO_DRIVER=$L
su tab -c 'PULSE_CLIENTCONFIG=/dev/null pulseaudio --kill'; sleep 1; echo "== without PulseAudio"; run "as before"; run "only pulseaudio" SDL_AUDIO_DRIVER=pulseaudio; run "with our variable" SDL_AUDIO_DRIVER=$L; true
