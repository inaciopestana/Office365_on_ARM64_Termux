#!/usr/bin/env python3
"""Reads the log that slideshow.py left (nothing is opened or changed) and keeps what matters around each slide show. usage: slideshow-log.py [HH:MM:SS ...]"""
import collections, glob, os, re, sys, time

CACHE = os.path.expanduser("~/.cache/office365")
logs = [x for x in glob.glob(CACHE + "/opening-*.log") if os.path.getsize(x) > 3e6]
logs = [x for x in sorted(logs, key=os.path.getmtime, reverse=True) if b"ppcore.dll" in open(x, "rb").read()]
if not logs:
    sys.exit("no large PowerPoint log found")
path = os.environ.get("LOG") or logs[0]
NOISE = re.compile(r"_(AddRef|Release|QueryInterface|GetPrivateData|SetPrivateData\w*|create_resource)\b|dump_feature|decommit-caller|prepare_exception|FSCTL_PIPE|lsteamclient|loaddll|Etw|netprofm|:(ole|bcrypt|msctf|xmllite|combase|uiautomation|oleacc|wtsapi|secur32|ntdll|mountmgr):")


def clean(x):
    x = re.sub(r'L?"((?:[^"\\]|\\.)*)"(\.\.\.)?', lambda m: '"%s"' % (m[1] if re.fullmatch(r"[A-Za-z0-9_.:{}#-]{1,48}", m[1]) and "@" not in m[1] else "<text>"), x)
    return re.sub(r"[A-Za-z]:\\\S+", "<path>", x)[:260]


rows, exe = [], {}
with open(path, errors="replace") as f:
    for l in f:
        m = re.match(r"(\d+)\.(\d+):([0-9a-f]{4,}):([0-9a-f]{4,}):(.*)", l)
        if m:
            e = re.match(r'.*Loaded L"[^"]*\\\\([^"\\]+\.exe)" at ', m[5], re.I)
            if e:
                exe[m[3]] = e[1]
            rows.append((int(m[1]) + int(m[2]) / 1000, m[3], m[4], m[5]))
end = os.path.getmtime(path)
off = min((time.time() - time.clock_gettime(c) for c in (time.CLOCK_BOOTTIME, time.CLOCK_MONOTONIC)), key=lambda x: abs(rows[-1][0] + x - end))
hm = lambda t: time.strftime("%H:%M:%S", time.localtime(t + off)) + ".%03d" % ((t + off) % 1 * 1000)
print("%s, %d dated lines, %s to %s" % (os.path.basename(path), len(rows), hm(rows[0][0]), hm(rows[-1][0])))
print("== swap chains, composition and full screen, in the whole session")
last, n = None, 0
for t, pid, tid, x in rows:
    if re.search(r"(?i):dcomp:|CreateSwapChain|Created swapchain|ResizeBuffers|ResizeTarget|FullscreenState|MakeWindowAssociation|occlu|Unimplemented swap|DXGID3D10CreateDevice (d3d10|Created)|CreateDXGIFactory|WARP|not supported|SetSourceSize|RotationS|SetBackgroundColor|swapchain.*Release .* to 0", x) and not re.search("DiscardView|_AddRef", x):
        k = re.sub(r"[0-9a-fA-F]{8,16}", "#", x)
        if k == last:
            n += 1
            continue
        last = k
        print("  %s %s:%s %s" % (hm(t), exe.get(pid, pid)[:8], tid, clean(x)))
print("== pictures shown per swap chain (Present), by second")
c = collections.OrderedDict()
for t, pid, tid, x in rows:
    m = re.search(r"swapchain_Present1? iface ([0-9a-fA-F]+)", x)
    if m:
        c.setdefault((m[1], tid), collections.OrderedDict()).setdefault(hm(t)[:8], [0])[0] += 1
for (s, tid), d in c.items():
    print("  %s thread %s: %s" % (s, tid, " ".join("%s x%d" % (a, b[0]) for a, b in d.items())))
for show in sys.argv[1:]:
    h = time.localtime(rows[-1][0] + off)
    t0 = time.mktime(time.strptime("%04d-%02d-%02d %s" % (h.tm_year, h.tm_mon, h.tm_mday, show), "%Y-%m-%d %H:%M:%S")) - off
    print("== from 2 s before to 9 s after %s" % show)
    seen, out = collections.Counter(), 0
    for t, pid, tid, x in rows:
        if t0 - 2 <= t <= t0 + 9 and not NOISE.search(x):
            k = (tid, re.sub(r"[0-9a-fA-F]{8,16}|0x[0-9a-fA-F]+", "#", x))
            seen[k] += 1
            if seen[k] <= 6 and out < 900:
                out += 1
                print("  %s %s:%s %s" % (hm(t), exe.get(pid, pid)[:8], tid, clean(x)))
    print("  -- repeated: " + "; ".join("%s %s x%d" % (k[0], clean(k[1])[:90], v) for k, v in seen.most_common(25) if v > 6))
