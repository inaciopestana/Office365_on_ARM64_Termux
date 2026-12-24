#!/usr/bin/env python3
"""Diagnosis: why does Word's first request for Microsoft's list of addresses get no answer right after the installation?
Opens Word up to 3 times without the stored list, as in the first opening, and watches the connections from outside. Nothing is signed out
and no document is touched. The report has no names, e-mails, tokens or document names. The stored list is put back if a new one does not arrive."""
import collections, glob, os, re, shutil, socket, subprocess, sys, threading, time

H = os.path.expanduser("~")
sys.path.insert(0, H + "/.local/share/office365")
sys.dont_write_bytecode = True
import office365 as o

HOST, ST = "officeclient.microsoft.com", {1: "ESTABLISHED", 2: "SYN_SENT", 3: "SYN_RECV", 4: "FIN_WAIT1", 5: "FIN_WAIT2", 6: "TIME_WAIT", 7: "CLOSE", 8: "CLOSE_WAIT", 9: "LAST_ACK", 11: "CLOSING"}
KNOWN = re.compile(r"(?i)^[\w.-]*(microsoft\.com|office\.com|office\.net|live\.com|live\.net|microsoftonline\.com|digicert\.com|msocsp\.com)$")
KEY = re.compile(r"\[Software\\\\Microsoft\\\\Office\\\\16\.0\\\\Common\\\\Internet\\\\WebServiceCache\\\\AllUsers\\\\officeclient\.microsoft\.com[^\]]*\]", re.I)
WAIT, OPENINGS = int(os.environ.get("WAIT", "60")), int(os.environ.get("OPENINGS", "3"))
o.load()
say, P, CACHE = o.say, o.P, o.CACHE
FILES = P + "/drive_c/users/*/AppData/Local/Microsoft/Office/16.0/WebServiceCache/AllUsers/" + HOST + "/*"
hm = lambda t: time.strftime("%H:%M:%S", time.localtime(t)) + ".%03d" % (t % 1 * 1000)


def clean(line):
    def s(m):
        v = m[1]
        return '"%s"' % v if KNOWN.match(v) or re.fullmatch(r"[0-9a-fA-F.:]+", v) else '"<text>"'
    line = re.sub(r'L?"((?:[^"\\]|\\.)*)"(\.\.\.)?', s, line)
    return o.mask(line)[:190]


class Watch(threading.Thread):
    """Notes every change of the connections to port 443, as the kernel sees them, and tries the same server from outside Wine."""
    def __init__(self):
        super().__init__(daemon=True)
        self.end, self.seen, self.native = False, collections.OrderedDict(), []

    def table(self):
        for f in ("/proc/net/tcp", "/proc/net/tcp6"):
            try:
                rows = open(f).read().splitlines()[1:]
            except OSError:
                continue
            for r in rows:
                c = r.split()
                ip, port = c[2].split(":")
                if port == "01BB":
                    b = bytes.fromhex(ip)
                    b = b"".join(b[i:i + 4][::-1] for i in range(0, len(b), 4))
                    yield (c[1], socket.inet_ntop(socket.AF_INET if len(b) == 4 else socket.AF_INET6, b)), int(c[3], 16)

    def run(self):
        first = set(k for k, _ in self.table())
        threading.Thread(target=self.outside, daemon=True).start()
        while not self.end:
            now, here = time.time(), set()
            for k, st in self.table():
                here.add(k)
                l = self.seen.setdefault(k, [] if k not in first else [(0, 0)])
                if not l or l[-1][1] != st:
                    l.append((now, st))
            for k, l in self.seen.items():
                if k not in here and l[-1][1] != -1:
                    l.append((now, -1))
            time.sleep(0.1)

    def outside(self):
        while not self.end:
            t = time.time()
            try:
                ip = socket.getaddrinfo(HOST, 443, socket.AF_INET, socket.SOCK_STREAM)[0][4][0]
                a = time.time()
                socket.create_connection((ip, 443), 8).close()
                self.native.append((t, ip, "name %d ms, connect %d ms" % ((a - t) * 1000, (time.time() - a) * 1000)))
            except OSError as e:
                self.native.append((t, "", "FAILED after %.1f s: %s" % (time.time() - t, e)))
            time.sleep(3)


def forget():
    """The state of a new installation: no stored list. Only with Wine closed."""
    t = o.read(P + "/user.reg")
    new = "".join(p for p in re.split(r"(?m)^(?=\[)", t) if not KEY.match(p))
    if new != t:
        o.write(P + "/user.reg", new)
    for x in glob.glob(FILES):
        shutil.move(x, os.path.join(SAFE, "list-%s-%s" % (time.strftime("%H%M%S"), os.path.basename(x))))


def opening(n):
    o.close_wine()
    forget()
    w, t0 = Watch(), time.time()
    w.start()
    env = dict(os.environ, WINEDEBUG="err+all,fixme-all,+loaddll,+timestamp,+pid,+tid,+winhttp" + (",+winsock" if n > 1 else ""))
    say("== opening %d, %s%s" % (n, hm(t0), " (with details of the sockets)" if n > 1 else ""))
    with open(SAFE + "/begin.log", "a") as f:
        p = subprocess.Popen(["bash", o.DIR + "/launcher/begin.sh", "WINWORD"], env=env, stdin=subprocess.DEVNULL, stdout=f, stderr=f, start_new_session=True)
    came = None
    while time.time() - t0 < WAIT and p.poll() is None:
        time.sleep(0.5)
        if any(os.path.getsize(x) > 50000 for x in glob.glob(FILES)):
            came = time.time()
            break
    say("   list of addresses: " + ("arrived %.0f s after Word was called" % (came - t0) if came else "did NOT arrive in %.0f s" % (time.time() - t0)))
    time.sleep(min(6, WAIT))
    flag = CACHE + "/stopping"
    o.write(flag, "")
    o.wine("taskkill", "/IM", "WINWORD.EXE", limit=20)
    time.sleep(min(4, WAIT))
    o.close_wine()
    try:
        p.wait(30)
    except subprocess.TimeoutExpired:
        pass
    os.remove(flag)
    w.end = True
    logs = [x for x in glob.glob(CACHE + "/opening-*.log") + glob.glob(CACHE + "/crash-*.log") if os.path.getmtime(x) >= t0]
    text = "".join(o.read(x) for x in sorted(logs, key=os.path.getmtime))
    try:
        show(text, t0, w)
    finally:
        for x in logs:
            os.remove(x)       # this opening's log was made by this test and may have tokens in it
    return bool(came)


def show(text, t0, w):
    rows, threads = [], collections.OrderedDict()
    for l in text.splitlines():
        m = re.match(r"(\d+)\.(\d+):([0-9a-f]{4,}):([0-9a-f]{4,}):(.*)", l)
        if m:
            rows.append((int(m[1]) + int(m[2]) / 1000, m[3], m[4], m[5]))
    if not rows:
        say("   (no dated lines in the log: %d bytes)" % len(text))
        return
    # Wine counts the time since the tablet was turned on; which clock it uses is found by what fits this opening
    off = min((time.time() - time.clock_gettime(c) for c in (time.CLOCK_BOOTTIME, time.CLOCK_MONOTONIC)), key=lambda x: abs(rows[0][0] + x - t0))
    calls = collections.Counter()
    for t, pid, tid, x in rows:
        if "winhttp:WinHttpConnect" in x and "L\"" in x:
            h = re.search(r'L"([^"]*)"', x)[1]
            calls[h if KNOWN.match(h) else "<other>"] += 1
            if h.lower() == HOST:
                threads.setdefault((pid, tid), t)
    say("   servers asked through WinHTTP: " + ", ".join("%s x%d" % c for c in calls.most_common(14)))
    say("   processes: " + ", ".join("%s=%s" % x for x in sorted({(m[2], m[1]) for m in (re.match(r'.*Loaded L"[^"]*\\\\([^"\\]+\.exe)" at .*#(.*)', "%s#%s" % (x, pid), re.I) for _, pid, _, x in rows) if m})[:14]))
    for (pid, tid), start in list(threads.items())[:4]:
        say("   -- thread %s:%s, from the first request to %s" % (pid, tid, HOST))
        last = None
        k = 0
        for t, a, b, x in rows:
            if (a, b) == (pid, tid) and start - 0.3 <= t < start + 45 and re.search(r"winhttp|winsock", x) and not re.search(r"(?i)header|authoriz|cookie|grab_object|release_object|free_handle|recv |ReadFile|read_line|async_recv|ioctl|query_option|set_option|callback|WinHttp(Set|Query)Option|crack|Add", x):
                k += 1
                if k > 25:
                    break
                say("   %s%s %s" % (hm(t + off), " (+%.1f s)" % (t - last) if last and t - last > 1 else "", clean(x)))
                last = t
    try:
        say("   address given to Office: " + o.read(CACHE + "/names").strip())
    except OSError:
        pass
    say("   -- the same server, tried from outside Wine")
    bad = [x for x in w.native if "FAILED" in x[2]]
    say("   %d attempts, %d failed" % (len(w.native), len(bad)))
    for x in (w.native[:6] + bad[:6]):
        say("      %s %s %s" % (hm(x[0]), x[1], x[2]))
    say("   -- connections to port 443 as the kernel saw them (the ones that took more than 1 s to be answered, and Microsoft's 52.x)")
    k = 0
    for (local, ip), l in w.seen.items():
        if l[0][0] == 0:
            continue
        slow = any(a[1] == 2 and (l[i + 1][0] if i + 1 < len(l) else time.time()) - a[0] > 1 for i, a in enumerate(l))
        if (slow or ip.startswith("52.")) and k < 60:
            k += 1
            say("      %s%s  %s" % ("SLOW " if slow else "", ip, ", ".join("%s %s" % (hm(t), ST.get(st, "gone" if st == -1 else st)) for t, st in l[:7])))


if o.is_open():
    o.die("Word, Excel or PowerPoint is open. Save your work, close them and run this again.")
SAFE = CACHE + time.strftime("/first-request-%Y%m%d-%H%M%S")
os.makedirs(SAFE)
o.close_wine()
shutil.copy2(P + "/user.reg", SAFE + "/user.reg")
kept = [(x, os.path.join(SAFE, "kept-" + os.path.basename(x))) for x in glob.glob(FILES)]
for a, b in kept:
    shutil.copy2(a, b)
say("Word opens and closes by itself %d times (about %d minutes). Do not touch it." % (OPENINGS, OPENINGS * 1.5))
fix = os.path.exists(o.DIR + "/data/names.so")
say("fix installed (names.so): " + ("yes" if fix else "NO: update first"))
if fix:
    subprocess.run([sys.executable, o.DIR + "/launcher/names.py", "--show"])
got = 0
try:
    for n in range(1, OPENINGS + 1):
        got += opening(n)
finally:
    o.close_wine()
    if not (o.addresses_ready() and glob.glob(FILES)):
        shutil.copy2(SAFE + "/user.reg", P + "/user.reg")
        for a, b in kept:
            shutil.copy2(b, a)
        say("the stored list was put back")
say("== the list arrived in %d of %d openings" % (got, OPENINGS))
