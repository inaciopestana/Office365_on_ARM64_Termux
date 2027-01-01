#!/usr/bin/env python3
"""watch.py open APP PREFIX START_MS LABEL     times of one opening: first window, main window, calm
watch.py idle PREFIX SECONDS                what Wine costs while it waits
Only names of programs and numbers are printed."""
import ctypes as c, glob, os, re, sys, time
TCK = os.sysconf("SC_CLK_TCK")
OLD = set(os.listdir("/proc"))      # what was running before: not looked at again, so that the measuring itself costs nothing


def environ(p):
    try:
        with open("/proc/%s/environ" % p, "rb") as f:
            return f.read().split(b"\0")
    except OSError:
        return []


def name(p):
    try:
        with open("/proc/%s/cmdline" % p, "rb") as f:
            a = f.read().replace(b"\0", b" ").decode("utf-8", "replace")
    except OSError:
        return ""
    if "identity_ui" in a:
        return "sign-in bridge"
    m = re.findall(r"[^\\/ ]+\.(?:exe|EXE)|wineserver", a)
    return m[0] if m else os.path.basename(a.split(" ")[0])


def procs(prefix):
    w, r = ("WINEPREFIX=" + prefix).encode(), {}
    for d in glob.glob("/proc/[0-9]*"):
        p = d[6:]
        n = name(p)
        if n and (n in ("sign-in bridge", "wineserver") or w in environ(p) and re.search(r"(?i)\.exe$", n)):
            r[p] = n
    return r


def cpu(p):
    try:
        with open("/proc/%s/stat" % p) as f:
            a = f.read().rsplit(")", 1)[1].split()
        return (int(a[11]) + int(a[12])) / TCK, int(a[19]) / TCK
    except (OSError, IndexError):
        return 0.0, 0.0


class X:
    def __init__(s):
        s.x = c.CDLL("libX11.so.6")
        s.x.XOpenDisplay.restype = c.c_void_p
        s.d = c.c_void_p(s.x.XOpenDisplay(None))
        assert s.d.value, "no screen"
        s.HANDLER = c.CFUNCTYPE(c.c_int, c.c_void_p, c.c_void_p)
        s.h = s.HANDLER(lambda a, b: 0)
        s.x.XSetErrorHandler(s.h)
        s.x.XDefaultRootWindow.restype = c.c_ulong
        s.root = s.x.XDefaultRootWindow(s.d)
        s.x.XInternAtom.restype = c.c_ulong
        s.list = s.x.XInternAtom(s.d, b"_NET_CLIENT_LIST", 0)
        s.cls = s.x.XInternAtom(s.d, b"WM_CLASS", 0)
        s.width = s.x.XDisplayWidth(s.d, 0)

    def prop(s, w, a):
        t, f, n, left, data = c.c_ulong(), c.c_int(), c.c_ulong(), c.c_ulong(), c.c_void_p()
        if s.x.XGetWindowProperty(s.d, c.c_ulong(w), c.c_ulong(a), c.c_long(0), c.c_long(4096), 0, c.c_ulong(0), c.byref(t), c.byref(f), c.byref(n), c.byref(left), c.byref(data)) or not data:
            return None
        r = list(c.cast(data, c.POINTER(c.c_ulong))[:n.value]) if f.value == 32 else c.string_at(data, n.value)
        s.x.XFree(data)
        return r

    def windows(s, word):
        for w in s.prop(s.root, s.list) or []:
            k = s.prop(w, s.cls)
            if isinstance(k, bytes) and word in k.lower():
                r, x, y, ww, hh, b, dd = c.c_ulong(), c.c_int(), c.c_int(), c.c_uint(), c.c_uint(), c.c_uint(), c.c_uint()
                if s.x.XGetGeometry(s.d, c.c_ulong(w), c.byref(r), c.byref(x), c.byref(y), c.byref(ww), c.byref(hh), c.byref(b), c.byref(dd)):
                    yield w, ww.value, hh.value


def opening(app, prefix, t0, label, before=()):
    x, t0 = X(), int(t0) / 1000
    now = lambda: time.time() - t0
    old = {w for w, _, _ in x.windows(b"office365-" + app.lower().encode())} if before else set()
    first = main = calm = None
    mine, samples, rates, scan = set(), [], [], 0
    while now() < 90:
        for w, a, b in x.windows(b"office365-" + app.lower().encode()):
            if w in old:
                continue
            if first is None:
                first = now()
            if main is None and a >= x.width * 0.45 and b >= 400:
                main = now()
        if now() > scan:
            scan = now() + 0.25
            mine = {p for p in os.listdir("/proc") if p.isdigit() and p not in OLD and name(p).upper() == app + ".EXE"}
        samples.append((now(), sum(cpu(p)[0] for p in mine)))
        if main is not None:
            late = next((q for q in reversed(samples) if q[0] <= samples[-1][0] - 1.5 and q[0] >= main), None)
            if late:
                rates.append((late[0], (samples[-1][1] - late[1]) / (samples[-1][0] - late[0])))
                if rates[-1][1] < 0.25 or now() > main + 20:
                    break
        time.sleep(0.03)
    if rates:       # calm: as calm as it gets in this time (some apps never stop completely)
        least = min(q[1] for q in rates)
        calm = next(q[0] for q in rates if q[1] <= least + 0.2)
    if main is None:
        print("  the window did not appear", flush=True)
        return 1
    with open("/proc/uptime") as f:
        boot = time.time() - float(f.read().split()[0])
    all_ = procs(prefix)
    used = {p: cpu(p) for p in all_}
    a = sum(v[0] for p, v in used.items() if all_[p].upper() == app + ".EXE")
    print("  first window %.1f s, main window %.1f s, calm %.1f s, CPU: %s %.1f s, the others %.1f s" % (first, main, calm or -1, app, a, sum(v[0] for v in used.values()) - a), flush=True)
    print("DETAIL " + "; ".join("%s %+.1fs cpu %.1f" % (all_[p], used[p][1] + boot - t0, used[p][0]) for p in sorted(all_, key=lambda p: used[p][1])))
    print("ROW %s|%s|%.2f|%.2f|%.2f|%.2f" % (app, label, first, main, calm or 90, sum(v[0] for v in used.values())))
    return 0


def idle(prefix, secs):
    a = {p: cpu(p)[0] for p in procs(prefix)}
    time.sleep(float(secs))
    b = {p: cpu(p)[0] for p in a}
    n, tot = procs(prefix), 0
    for p in a:
        m = 0
        try:
            with open("/proc/%s/smaps_rollup" % p) as f:
                m = sum(int(x) for x in re.findall(r"(?m)^(?:Pss|SwapPss): +(\d+)", f.read())) / 1024
        except OSError:
            pass
        tot += m
        print("DETAIL %s: %.0f MB, %.2f s of CPU" % (n.get(p, "?"), m, b[p] - a[p]))
    print("  waiting: %.0f MB of memory, %.1f%% of one processor core" % (tot, 100 * sum(b[p] - a[p] for p in a) / float(secs)))


if sys.argv[1] == "open":
    sys.exit(opening(*sys.argv[2:6]))
if sys.argv[1] == "second":
    sys.exit(opening(*sys.argv[2:6], before=(1,)))
idle(*sys.argv[2:4])
