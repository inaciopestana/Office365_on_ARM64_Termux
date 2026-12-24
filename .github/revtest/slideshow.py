#!/usr/bin/env python3
"""Diagnosis: PowerPoint's slide show opens a white window. Opens PowerPoint with a log of how windows get their picture (DirectComposition, DXGI) and,
for each full-screen window that appears, notes what was created and drawn. Nothing is changed. The report has no names, e-mails, titles or paths."""
import collections, glob, os, re, subprocess, sys, time

H = os.path.expanduser("~")
sys.path.insert(0, H + "/.local/share/office365")
sys.dont_write_bytecode = True
import office365 as o

APP = os.environ.get("APP", "POWERPNT")
SHOTS = os.environ.get("SHOTS", "/mnt/sdcard/Download" if os.access("/mnt/sdcard/Download", os.W_OK) else H)
o.load()
say, P, CACHE = o.say, o.P, o.CACHE
hm = lambda t: time.strftime("%H:%M:%S", time.localtime(t)) + ".%03d" % (t % 1 * 1000)


def out(*a):
    try:
        return subprocess.run(a, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=10, text=True, errors="replace").stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def clean(x):
    x = re.sub(r'L?"((?:[^"\\]|\\.)*)"(\.\.\.)?', lambda m: '"%s"' % (m[1] if re.fullmatch(r"[A-Za-z0-9_.:{}#-]{1,48}", m[1]) and "@" not in m[1] else "<text>"), x)
    return re.sub(r"[A-Za-z]:\\\S+", "<path>", x)[:230]


def options():
    """Names and values of the settings about graphics; only numbers."""
    res, on = {}, ""
    for l in o.read(P + "/user.reg").splitlines():
        m = re.match(r"\[(.*?)\]", l)
        if m:
            on = m[1].replace("\\\\", "\\")
        elif re.search(r"(?i)Office\\16\.0\\(PowerPoint\\Options|Common\\Graphics)$", on):
            m = re.match(r'"([^"]+)"=dword:([0-9a-f]{8})', l)
            if m:
                res[on.split("16.0\\")[1] + "\\" + m[1]] = m[2]
    return res


def windows():
    ids = re.findall(r"0x[0-9a-f]+", out("xprop", "-root", "_NET_CLIENT_LIST"))
    res = {}
    for i in ids:
        t = out("xwininfo", "-id", i)
        g = dict(re.findall(r"(Absolute upper-left X|Absolute upper-left Y|Width|Height|Depth|Map State|Override Redirect State): +(\S+)", t))
        if "Width" in g:
            res[i] = g
    return res


def tree(i):
    for l in out("xwininfo", "-tree", "-id", i).splitlines():
        m = re.match(r'(\s+)(0x[0-9a-f]+) .*?(\d+x\d+[+-]-?\d+[+-]-?\d+)', l)
        if m:
            c = re.search(r'\("([^"]*)" "([^"]*)"\)', l)
            st = re.search(r"Map State: (\S+)", out("xwininfo", "-id", m[2]))
            d = re.search(r"Depth: (\d+)", out("xwininfo", "-id", m[2]))
            say("      %s%s %s class %s, %s, depth %s" % (m[1][:8], m[2], m[3], c[1] if c else "-", st[1] if st else "?", d[1] if d else "?"))


if o.is_open():
    o.die("Word, Excel or PowerPoint is open. Save your work, close them and run this again.")
before = options()
say("graphics settings: " + (", ".join("%s=%s" % x for x in sorted(before.items()) if re.search(r"(?i)hardw|accel|graph|render|slide|show|dx|d3d", x[0])) or "none stored"))
t0 = time.time()
env = dict(os.environ, WINEDEBUG=os.environ.get("CHANNELS", "err+all,fixme+all,+timestamp,+pid,+tid,+loaddll,+dcomp,+dxgi"))
p = subprocess.Popen(["bash", o.DIR + "/launcher/begin.sh", APP], env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
say("PowerPoint is opening. Follow the steps you were given; this ends by itself when you close PowerPoint.")
root = [int(x) for x in re.findall(r"(\d+)x(\d+)\+0\+0", out("xwininfo", "-root"))[0]] if re.findall(r"(\d+)x(\d+)\+0\+0", out("xwininfo", "-root")) else [0, 0]
known, shows, n = set(), [], 0
while p.poll() is None or o.is_open():
    for i, g in windows().items():
        if i in known:
            continue
        known.add(i)
        w, h = int(g["Width"]), int(g["Height"])
        full = root[0] and w >= root[0] * .97 and h >= root[1] * .97
        say("%s new window %s %dx%d+%s+%s depth %s%s" % (hm(time.time()), i, w, h, g.get("Absolute upper-left X"), g.get("Absolute upper-left Y"), g.get("Depth"), "  <- full screen" if full else ""))
        if full:
            n += 1
            shows.append((n, time.time()))
            time.sleep(6)
            tree(i)
            out("xfce4-screenshooter", "-f", "-s", "%s/slideshow-%d.png" % (SHOTS, n))
            say("   picture: slideshow-%d.png" % n)
    time.sleep(0.5)
o.close_wine()
logs = [x for x in glob.glob(CACHE + "/opening-*.log") + glob.glob(CACHE + "/crash-*.log") if os.path.getmtime(x) >= t0]
rows = []
for x in sorted(logs, key=os.path.getmtime):
    with open(x, errors="replace") as f:
        for l in f:
            m = re.match(r"(\d+)\.(\d+):([0-9a-f]{4,}):([0-9a-f]{4,}):(.*)", l)
            if m:
                rows.append((int(m[1]) + int(m[2]) / 1000, m[3], m[4], m[5]))
say("log: %d dated lines, %s" % (len(rows), ", ".join("%.1f MB" % (os.path.getsize(x) / 1e6) for x in logs)))
if rows:
    off = min((time.time() - time.clock_gettime(c) for c in (time.CLOCK_BOOTTIME, time.CLOCK_MONOTONIC)), key=lambda x: abs(rows[0][0] + x - t0))
    exe = {}
    for t, pid, tid, x in rows:
        m = re.match(r'.*Loaded L"[^"]*\\\\([^"\\]+\.exe)" at ', x, re.I)
        if m:
            exe[pid] = m[1]
    dll = sorted({m[1].lower() + (" (" + m[2] + ")") for m in (re.match(r'.*Loaded L"[^"]*\\\\([^"\\]+\.dll)" at \S+: (\w+)', x, re.I) for _, _, _, x in rows) if m and re.search(r"(?i)^(d3d|dxgi|dcomp|d2d|dwrite|ppcore|windows\.ui|opengl|winevulkan|mf|evr|dwm|uiautom)", m[1])})
    say("graphics DLLs: " + ", ".join(dll))

    def report(title, sel, limit):
        seen = collections.OrderedDict()
        for t, pid, tid, x in sel:
            x = clean(x)
            k = (pid, tid, re.sub(r"0x[0-9a-fA-F]+|\b[0-9a-fA-F]{8,16}\b", "#", x))
            if k in seen:
                seen[k][0] += 1
                seen[k][2] = t
            else:
                seen[k] = [1, t, t, x]
        say("== %s: %d different lines" % (title, len(seen)))
        for (pid, tid, _), (c, a, b, x) in list(seen.items())[:limit]:
            say("  %s%s %s:%s %s" % (hm(a + off), " x%d until %s" % (c, hm(b + off)) if c > 1 else "", exe.get(pid, pid)[:12], tid, x))
    first = shows[0][1] if shows else time.time()
    report("before the first show: creations", [r for r in rows if r[0] + off < first - 6 and re.search(r"(?i)create|make_window|target|swapchain_init|QueryInterface.*not", r[3]) and re.search(r":(dcomp|dxgi|d3d11|d2d|ui)[:_]", r[3])], 120)
    for n, t in shows:
        report("show %d, from 6 s before its window to 10 s after" % n, [r for r in rows if t - 6 <= r[0] + off <= t + 10 and "loaddll" not in r[3]], 330)
    report("everything that is not implemented or failed", [r for r in rows if re.match(r"(fixme|err):", r[3])], 260)
after = options()
say("settings that changed: " + (", ".join("%s: %s -> %s" % (k, before.get(k, "none"), after.get(k, "none")) for k in sorted(set(before) | set(after)) if before.get(k) != after.get(k)) or "none"))
