#!/usr/bin/env python3
# The part of scrcpy that runs in the phone, pretended: sends a picture, and writes down what it receives. argv: port options...
import os, re, socket, struct, sys, threading, time
B = os.environ["B"]; port = int(open(B + "/port.rev").read()); opts = dict(x.split("=", 1) for x in sys.argv[1:] if "=" in x)
open(B + "/server.log", "a").write(" ".join(sys.argv[1:]) + "\n")
if "new_display" in opts: print("[server] INFO: New display: %s (id=%s)" % (opts["new_display"], open(B + "/newid").read().strip() if os.path.exists(B + "/newid") else "7"), flush=True)
c = lambda: socket.create_connection(("127.0.0.1", port))
v = c(); a = c() if opts.get("audio") != "false" else None; k = c()
v.sendall(b"pretend".ljust(64, b"\x00")); v.sendall(b"h264" + struct.pack(">III", 0x80000000, 640, 400))
if a: a.sendall(b"\0\0\0\0")      # no audio
data = open(B + "/v.h264", "rb").read(); nals = [b"\0\0\0\x01" + x.rstrip(b"\0") for x in re.split(rb"\x00\x00\x01", data) if x.strip(b"\0")]; kind = lambda n: n[4] & 31
conf = next(n for n in nals if kind(n) == 7) + next(n for n in nals if kind(n) == 8); pics = [n for n in nals if kind(n) == 5]
v.sendall(struct.pack(">QI", 1 << 62, len(conf)) + conf)
def play():
    t = 0
    while True:
        for p in pics:
            try: v.sendall(struct.pack(">QI", 1 << 61 | t, len(p)) + p)
            except OSError: os._exit(0)
            t += 200000; time.sleep(0.2)
threading.Thread(target=play, daemon=True).start()
NAMES = dict(x.split("=") for x in open(B + "/keycodes").read().split())
log = open(B + "/keys.log", "a", buffering=1); f = k.makefile("rb")
while True:
    t = f.read(1)
    if not t: break
    t = t[0]
    if t == 0:
        act, code, rep, meta = struct.unpack(">BIII", f.read(13))
        m = "+".join(n for n, b in (("shift", 1), ("alt", 2), ("ctrl", 0x1000), ("meta", 0x10000)) if meta & b)
        if not rep: log.write("%s %s%s\n" % (("down", "up")[act], NAMES.get(str(code), code), " [" + m + "]" if m else ""))
    elif t == 1: log.write("text %r\n" % f.read(struct.unpack(">I", f.read(4))[0]).decode())
    elif t == 2: f.read(31)
    elif t == 3: f.read(20)
    elif t in (4, 8): log.write("message %d %d\n" % (t, f.read(1)[0]))
    elif t == 10: log.write("screen %s\n" % ("on" if f.read(1)[0] else "off"))
    elif t == 9: f.read(9); f.read(struct.unpack(">I", f.read(4))[0]); log.write("clipboard\n")
    else: log.write("message %d\n" % t)
os._exit(0)
