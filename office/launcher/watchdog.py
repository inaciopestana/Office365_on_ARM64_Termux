#!/usr/bin/env python3
"""Opens an Office app, keeps a light log and opens it again if it crashes while opening. usage: watchdog.py WINWORD|EXCEL|POWERPNT"""
import glob, os, re, subprocess, sys, threading, time
from concurrent.futures import ThreadPoolExecutor
H = os.path.expanduser("~")
APP = sys.argv[1]
P, R, DIR = (os.environ[x] for x in ("O365_PREFIX", "O365_RUNNER", "O365_DIR"))
D = H + "/.cache/office365"
N = int(os.environ.get("OFFICE365_ATTEMPT", "1"))
EARLY, LIMIT = float(os.environ.get("OFFICE365_EARLY", "45")), 3


def alive():
    target = ("WINEPREFIX=" + P).encode()
    for d in glob.glob("/proc/[0-9]*"):
        try:
            with open(d + "/cmdline", "rb") as f:
                if (APP + ".EXE").encode() not in f.read().upper():
                    continue
            with open(d + "/environ", "rb") as f:
                if d[6:] != str(os.getpid()) and target in f.read().split(b"\0"):
                    return True
        except OSError:
            continue
    return False


def warm_up():
    """Reads beforehand the files the app loaded last time: the opening does not wait for the storage."""
    try:
        with open(D + "/files.txt") as f:
            names = f.read().splitlines()
    except OSError:
        return

    def read(x):
        try:
            with open(x, "rb", buffering=0) as f:
                while f.read(1 << 22):
                    pass
        except OSError:
            pass
    with ThreadPoolExecutor(6) as e:
        list(e.map(read, names))


def remember(text):
    """Keeps the list of files of this opening for the next one."""
    dlls = {x.split("\\")[-1].lower() for x in re.findall(r'Loaded L"([^"]+)"', text)}
    if len(dlls) < 150:
        return
    found = {}
    for root in (P + "/drive_c/Program Files/Microsoft Office/root", R + "/lib/wine/aarch64-windows", R + "/lib/wine/aarch64-unix"):
        for d, _, ns in os.walk(root):
            for n in ns:
                b = n.lower()
                if b in dlls or b[:-3] + ".dll" in dlls and b.endswith(".so"):
                    found[os.path.join(d, n)] = 1
    with open(D + "/files.new", "w") as f:
        f.write("\n".join(found) + "\n")
    os.replace(D + "/files.new", D + "/files.txt")


def keep_office_log(target):
    """Office's own log disappears after a few openings: copies the one of this crash."""
    fs = [x for x in glob.glob(P + "/drive_c/users/*/AppData/Local/Temp/Diagnostics/*/*.log") if os.path.getmtime(x) >= t]
    with open(target, "wb") as s:
        for x in sorted(fs, key=os.path.getmtime):
            with open(x, "rb") as f:
                s.write(f.read().rstrip(b"\0") + b"\n")


os.makedirs(D, exist_ok=True)
for old in sorted(glob.glob(D + "/opening-*.log"))[:-8] + sorted(glob.glob(D + "/crash-*"))[:-24]:
    os.remove(old)
if os.environ.get("OFFICE365_READY"):    # ready.sh already read them: if some are not in the memory any more, they are read while the app opens
    threading.Thread(target=warm_up, daemon=True).start()
elif os.environ.get("OFFICE365_NO_WARMUP") != "1":
    warm_up()
log = D + time.strftime("/opening-%Y%m%d-%H%M%S.log")
env = dict(os.environ)
env.setdefault("WINEDEBUG", "err+all,fixme-all,+loaddll")
t = time.time()
try:
    with open(log, "w") as f:
        rc = subprocess.call(["bash", DIR + "/launcher/launch.sh", APP], env=env, stdin=subprocess.DEVNULL, stdout=f, stderr=f)
except KeyboardInterrupt:
    sys.exit(130)
lasted = time.time() - t
with open(log, errors="replace") as f:
    text = f.read()
if re.search(r"\[error\]", text):
    sys.exit(re.search(r"\[error\].*", text)[0])
asked = os.path.exists(D + "/stopping")  # 'office365 stop' closed it on purpose
# with everything ready, a person can open an app and close it in less than 12 s; before, only a crash was that quick
SHORT = 4 if os.environ.get("OFFICE365_READY") else 12
crashed = not asked and lasted < EARLY and not alive() and (rc != 0 or lasted < SHORT or re.search(r"Unhandled exception code|ecdbg crash", text))
# guard (version.dll): records the crashes it avoided
avoided = len(re.findall(r"guard2108: repair #", text))
if avoided:
    with open(D + time.strftime("/repair-%Y%m%d-%H%M%S.txt"), "w") as f:
        f.write("\n".join(l for l in text.splitlines() if "guard2108" in l or "loaddll:build_module" in l) + "\n")
    print("the guard avoided %d crash(es) in this opening" % avoided, flush=True)
if not crashed:
    remember(text)
    if not asked:   # cloud fonts: only once, in the background (office365.py, fonts_auto)
        with open(D + "/fonts.log", "a") as f:
            subprocess.Popen([sys.executable, DIR + "/office365.py", "fonts", "auto"], stdin=subprocess.DEVNULL, stdout=f, stderr=f, start_new_session=True)
    sys.exit(rc)
crash = log.replace("/opening-", "/crash-")
with open(log, "a") as f:
    f.write("\n##### crash while opening: attempt %d, code %s, lasted %.0f s\n" % (N, rc, lasted))
os.replace(log, crash)
keep_office_log(crash[:-4] + "-office.txt")
if N >= LIMIT:
    sys.exit("%s crashed while opening %d times in a row; logs in %s" % (APP, N, D))
print("%s crashed while opening (code %s, %.0f s); opening again..." % (APP, rc, lasted), flush=True)
os.environ["OFFICE365_ATTEMPT"] = str(N + 1)
os.environ.pop("OFFICE365_READY", None)
os.execvp("bash", ["bash", DIR + "/launcher/begin.sh", APP])
