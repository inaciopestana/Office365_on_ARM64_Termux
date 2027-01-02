#!/usr/bin/env python3
"""Office 365 (ARM64 hybrid, version 2108): Word, Excel and PowerPoint on Ubuntu ARM64, with the modified Soda. Run as the desktop user, without sudo.

  office365 install             does everything, in steps; if it stops halfway, run it again and it continues
  office365 word|excel|powerpoint [files]       (and the other apps you installed)
  office365 account             signs in to the Microsoft account (opens Chrome) and tests it
  office365 status              shows what is installed and what is missing
  office365 settings            the window with the options below (also in the Office 365 menu)
  office365 adjust              redoes only the settings, without reinstalling Office
  office365 fonts status|windows|all     downloads Office's cloud fonts all at once
  office365 soda previous|newest         goes back to the older Soda that was kept, if it is still here, or to the newest one
  office365 clean               deletes what was only needed to install, and shows the space that each part uses
  office365 stop                stops Office, Wine and the sign-in bridge of this prefix
  office365 composition 2108|new         which windows.ui is registered (makes no difference today: docs/09)
  office365 file-window ubuntu|wine      the window of "Open" and "Save As": the one of Ubuntu, with the bookmarks of the file manager (default), or Wine's
  office365 ready on|off|status          Wine and the services of Office stay running while no app is open, so that the apps open sooner
  office365 double-click on|off          doc, xls and ppt files open in Office with a double click
  office365 scale 100|125|150|175|200    size of letters and buttons in Office, in %%
  office365 smooth-letters on|off        menus and boxes with smooth letters, or with the color fringes of old ClearType
  office365 cloud-fonts all|windows|none which fonts are downloaded by themselves
  office365 controllers on|off           Wine looks for game controllers all the time (off: Office has no use for them)
  office365 log on|off          Office's own detailed log, for diagnosis

Options of install:
  --language pt-BR      language of Office (default pt-BR; e.g. en-US, es-ES)
  --dpi 144             scale of Office (96 = 100%%, 144 = 150%%)
  --odt FILE            setup.exe or officedeploymenttool_*.exe already downloaded
  --runner FOLDER|ZIP   runner already installed, or soda-office365-arm64.zip already downloaded
  --prefix FOLDER       Wine folder (default ~/.wine-office365)
  --apps word,excel     which apps (default word,excel,powerpoint). outlook, onenote, access and publisher can be chosen too, but were
                        never tested here. To add one later, run install again with the new list; nothing is ever removed
  --no-account --no-menu --no-defaults    skip these steps
  --fonts all           Office's cloud fonts, downloaded by themselves when the first app is closed: all (default, about 1.5 GB),
                        windows or none
  --accept-terms        you have already read and accept Microsoft's terms (without it, the installer asks)
No password, ticket or e-mail address is shown on the screen. You need a Microsoft 365 subscription of your own."""
import argparse, base64, contextlib, fcntl, glob, hashlib, json, os, re, shutil, struct, subprocess, sys, tempfile, threading, time, urllib.request, zipfile, zlib

H = os.path.expanduser("~")
HERE = os.path.dirname(os.path.realpath(__file__))
DIR = H + "/.local/share/office365"
CONF, ENVF = H + "/.config/office365/config.json", H + "/.config/office365/environment.sh"
TERMS = H + "/.config/office365/terms-accepted"  # written by first-run.sh when the person accepted them at the beginning, in Termux
CACHE = H + "/.cache/office365"
CHROME = H + "/.local/bin/chrome-launch"
DATA = os.environ.get("XDG_DATA_HOME") or H + "/.local/share"
CONFIG = os.environ.get("XDG_CONFIG_HOME") or H + "/.config"
OFFICE_VERSION = "16.0.14326.20348"
ODT_PAGE = "https://www.microsoft.com/en-us/download/details.aspx?id=49117"
ODT_CDN = "https://officecdn.microsoft.com/pr/wsus/setup.exe"  # the ODT's setup.exe, current version
ODT_AUTHOR = "50facf295f357d8230b4d50678536148e32f34b4ac33387269d5a72c93ff810a"  # setup.exe used on the author's tablet
APPS = (("word", "Word", "WINWORD", "wordicon.exe", "Create and edit documents"),
        ("excel", "Excel", "EXCEL", "xlicons.exe", "Create and edit spreadsheets"),
        ("powerpoint", "PowerPoint", "POWERPNT", "pptico.exe", "Create and edit presentations"),
        ("outlook", "Outlook", "OUTLOOK", "outicon.exe", "E-mail and calendar"),          # from here on: never tested
        ("onenote", "OneNote", "ONENOTE", "joticon.exe", "Notes"),
        ("access", "Access", "MSACCESS", "accicons.exe", "Databases"),
        ("publisher", "Publisher", "MSPUB", "pubs.exe", "Publications"))
DEFAULT_APPS = ["word", "excel", "powerpoint"]
OOX = "application/vnd.openxmlformats-officedocument."
TYPES = {"word": (["application/msword", OOX + "wordprocessingml.document"],
                  ["application/rtf", "text/rtf", "application/msword-template", OOX + "wordprocessingml.template", "application/vnd.ms-word.document.macroenabled.12"]),
         "excel": (["application/vnd.ms-excel", OOX + "spreadsheetml.sheet"],
                   ["text/csv", OOX + "spreadsheetml.template", "application/vnd.ms-excel.sheet.macroenabled.12", "application/vnd.ms-excel.sheet.binary.macroenabled.12"]),
         "powerpoint": (["application/vnd.ms-powerpoint", OOX + "presentationml.presentation"],
                        [OOX + "presentationml.slideshow", OOX + "presentationml.template", "application/vnd.ms-powerpoint.presentation.macroenabled.12"]),
         "outlook": ([], ["application/vnd.ms-outlook"]), "onenote": ([], ["application/onenote"]),
         "access": ([], ["application/vnd.ms-access", "application/msaccess"]), "publisher": ([], ["application/vnd.ms-publisher"])}
# file types with the icon that Windows shows: name, class in the registry, type here, position of the icon in case the registry does not say it
FILES = {"word": (("doc", "Word.Document.8", "application/msword", 1), ("docx", "Word.Document.12", OOX + "wordprocessingml.document", 13),
                  ("docm", "Word.DocumentMacroEnabled.12", "application/vnd.ms-word.document.macroEnabled.12", None),
                  ("dot", "Word.Template.8", "application/msword-template", None), ("dotx", "Word.Template.12", OOX + "wordprocessingml.template", None),
                  ("dotm", "Word.TemplateMacroEnabled.12", "application/vnd.ms-word.template.macroEnabled.12", None)),
         "excel": (("xls", "Excel.Sheet.8", "application/vnd.ms-excel", 28), ("xlsx", "Excel.Sheet.12", OOX + "spreadsheetml.sheet", 1),
                   ("xlsm", "Excel.SheetMacroEnabled.12", "application/vnd.ms-excel.sheet.macroEnabled.12", None),
                   ("xlsb", "Excel.SheetBinaryMacroEnabled.12", "application/vnd.ms-excel.sheet.binary.macroEnabled.12", None),
                   ("xltx", "Excel.Template", OOX + "spreadsheetml.template", None),
                   ("xltm", "Excel.TemplateMacroEnabled", "application/vnd.ms-excel.template.macroEnabled.12", None)),
         "powerpoint": (("ppt", "PowerPoint.Show.8", "application/vnd.ms-powerpoint", 17), ("pptx", "PowerPoint.Show.12", OOX + "presentationml.presentation", 10),
                        ("pptm", "PowerPoint.ShowMacroEnabled.12", "application/vnd.ms-powerpoint.presentation.macroEnabled.12", None),
                        ("ppsx", "PowerPoint.SlideShow.12", OOX + "presentationml.slideshow", None),
                        ("ppsm", "PowerPoint.SlideShowMacroEnabled.12", "application/vnd.ms-powerpoint.slideshow.macroEnabled.12", None),
                        ("potx", "PowerPoint.Template.12", OOX + "presentationml.template", None),
                        ("potm", "PowerPoint.TemplateMacroEnabled.12", "application/vnd.ms-powerpoint.template.macroEnabled.12", None))}
# classes of windows.ui.dll that Office uses through Windows Runtime activation
UI_CLASSES = ["Windows.UI.Composition." + x for x in (
    "CompositionEffectSourceParameter", "CompositionPath", "Compositor", "Core.CompositorController", "Interactions.CompositionConditionalValue",
    "Interactions.InteractionTracker", "Interactions.InteractionTrackerInertiaRestingValue", "Interactions.VisualInteractionSource")] + [
    "Windows.UI.ViewManagement." + x for x in ("AccessibilitySettings", "InputPane", "UISettings", "UIViewSettings")]
GAMES = r"HKLM\System\ControlSet001\Services\winebus"
WXPNSE = "{12F0008F-2113-482A-80B3-FD5E91C12313}"
FONT, FONT_NAME = "office-symbols-arm64.ttf", "Office Symbols ARM64"
GECKO = ("wine-gecko-2.47.4-x86_64.msi", "https://dl.winehq.org/wine/wine-gecko/2.47.4/", "e590b7d988a32d6aa4cf1d8aa3aa3d33766fdd4cf4c89c2dcc2095ecb28d066f")
SUITE_ICON = ("https://upload.wikimedia.org/wikipedia/commons/0/0e/Microsoft_365_%282022%29.svg", "075dd6d9e9b412f8119bdc490a9204fb93ea725a33e6ce452aa208fda13beab3")
COMMON = r"Software\Microsoft\Office\16.0\Common"
MAIN_SCOPE = "service::ssl.live.com::MBI_SSL"
SCOPES = (MAIN_SCOPE, "service::officeapps.live.com::MBI_SSL_SHORT", "service::ssl.live.com::MBI_SSL_SHORT")
# the first version of this installer wrote these names in Portuguese
OLD_KEYS = {"prefixo": "prefix", "idioma": "language", "composicao": "composition", "fontes": "fonts", "termos": "terms"}
OLD_VALUES = {"tudo": "all", "nao": "none", "nova": "new"}
C = {}
RES = []


# ------------------------------------------------------------------ basics
def say(t):
    print(t, flush=True)


def die(t):
    say(t)
    sys.exit(1)


def check(name, good, extra="", required=True):
    RES.append((name, good or not required))
    say("  %-40s %s%s" % (name, "ok" if good else "MISSING" if required else "no", "  " + extra if extra else ""))
    return good


def read(p, mode="r"):
    with open(p, mode, **({} if "b" in mode else {"encoding": "utf-8", "errors": "surrogateescape"})) as f:
        return f.read()


def write(p, content, mode=None):
    """Replaces the file in one go; if it was a link, replaces the link and never the file it points to."""
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p + ".new", "wb") as f:
        f.write(content if isinstance(content, bytes) else content.encode("utf-8", "surrogateescape"))
    if mode is not None:
        os.chmod(p + ".new", mode)
    elif os.path.exists(p) and not os.path.islink(p):
        shutil.copymode(p, p + ".new")
    os.replace(p + ".new", p)


def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def mask(v):
    v = re.sub(r"[\w.+-]+(@|%40)[\w.-]+", "<email>", str(v))
    v = re.sub(r"\b(?!00000000480728C5)[0-9A-Fa-f]{16}\b", "<id16>", v, flags=re.I)
    return re.sub(r"[A-Za-z0-9+/=_.%!*$~-]{44,}", lambda m: "<%d>" % len(m.group()), v)


def download(url, target, name=""):
    """Downloads with progress and continues from where it stopped."""
    part = target + ".part"
    for attempt in range(5):
        have = os.path.getsize(part) if os.path.exists(part) else 0
        try:
            q = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", **({"Range": "bytes=%d-" % have} if have else {})})
            with urllib.request.urlopen(q, timeout=60) as r:
                if have and r.status != 206:
                    have = 0
                total = have + int(r.headers.get("Content-Length") or 0)
                shown = -1
                with open(part, "ab" if have else "wb") as f:
                    for b in iter(lambda: r.read(1 << 20), b""):
                        f.write(b)
                        have += len(b)
                        if total and have * 20 // total != shown:
                            shown = have * 20 // total
                            say("  %s %3d%%  (%d of %d MB)" % (name or os.path.basename(target), have * 100 // total, have // 10**6, total // 10**6))
            if not total or have >= total:
                os.replace(part, target)
                return
        except OSError as e:
            if getattr(e, "code", None) == 416 and have:
                os.replace(part, target)
                return
            if 400 <= (getattr(e, "code", None) or 0) < 500 and e.code not in (408, 429):
                raise OSError("%s answered %s" % (url, e))
            say("  the connection dropped (%s); trying again..." % e)
            time.sleep(3 * (attempt + 1))
    raise OSError("could not download " + url)


# ------------------------------------------------------------------ configuration
def load(a=None):
    C.update({"prefix": H + "/.wine-office365", "runner": "", "language": "pt-BR", "dpi": 144, "composition": "2108"})
    if os.path.exists(CONF):
        C.update({OLD_KEYS.get(k, k): OLD_VALUES.get(v, v) if isinstance(v, str) else v for k, v in json.loads(read(CONF)).items()})
    for k in ("prefix", "language", "dpi"):
        v = getattr(a, k, None)
        if v:
            C[k] = os.path.abspath(os.path.expanduser(v)) if k == "prefix" else v
    if getattr(a, "fonts", None):
        C["fonts"] = a.fonts
    if getattr(a, "apps", None):
        C["apps"] = pick_apps(a.apps)
    if not re.fullmatch(r"[a-z]{2,3}-[A-Z]{2}", C["language"]):
        die("STOP: invalid language: %s (use the form pt-BR, en-US, es-ES...)" % C["language"])
    global P, R, ROOT, S32
    P, R = C["prefix"], C["runner"]
    ROOT, S32 = P + "/drive_c/Program Files/Microsoft Office/root", P + "/drive_c/windows/system32"


def pick_apps(text):
    """'word,excel' or '1,2' -> ['word', 'excel'], in the order of APPS."""
    names = [x[0] for x in APPS]
    got = [names[int(x) - 1] if x.isdigit() and 0 < int(x) <= len(names) else x for x in re.split(r"[,\s]+", text.strip().lower()) if x]
    if not got or set(got) - set(names):
        die("STOP: unknown app in '%s'. Choose from: %s" % (text, ", ".join(names)))
    return [n for n in names if n in got]


def save():
    loc = C["language"].replace("-", "_")
    write(CONF, json.dumps(C, indent=1) + "\n")
    q = lambda v: "'" + v.replace("'", "'\\''") + "'"
    write(ENVF, "# written by office365.py; read by everything in %s/launcher\n" % DIR.replace(H, "~") + "".join("export %s=%s\n" % (k, q(v)) for k, v in (
        ("O365_PREFIX", P), ("O365_RUNNER", R), ("O365_DIR", DIR), ("O365_LOCALE", loc + ".UTF-8"), ("O365_LANGUAGE", loc + ":" + loc.split("_")[0]))))


def migrate():
    """Files left by the first version of this installer, whose names were in Portuguese."""
    if os.path.exists(DIR + "/lancador/lancar.sh"):
        subprocess.run(["bash", DIR + "/lancador/lancar.sh", "--parar"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for d in ("lancador", "ponte", "dados"):
        shutil.rmtree(DIR + "/" + d, ignore_errors=True)
    for f in (DIR + "/instala-odt.sh", DIR + "/dependencias.sh", H + "/.config/office365/ambiente.sh",
              DATA + "/applications/office365-retorno-login.desktop", *glob.glob(DATA + "/applications/office365-abre-*.desktop")):
        if os.path.exists(f):
            os.remove(f)
    for a, b in ((DIR + "/fontes-prontas", DIR + "/fonts-ready"), (CONFIG + "/mimeapps.list.antes-office365", CONFIG + "/mimeapps.list.before-office365")):
        if os.path.exists(a) and not os.path.exists(b):
            os.rename(a, b)


# ------------------------------------------------------------------ wine
def environment(over="winemenubuilder=d;mscoree=d"):
    loc = C["language"].replace("-", "_")
    return dict(os.environ, WINEPREFIX=P, WINEDEBUG="-all", WINEDLLOVERRIDES=over, DISPLAY=os.environ.get("DISPLAY", ":0"),
                LC_ALL=loc + ".UTF-8", LANG=loc + ".UTF-8", LANGUAGE=loc + ":" + loc.split("_")[0],
                FEX_APP_CONFIG=R + "/share/fex-emu/Config.json", FEX_APP_CONFIG_LOCATION=R + "/share/fex-emu")


def wine(*a, over="winemenubuilder=d;mscoree=d", limit=300, prog="wine"):
    try:
        r = subprocess.run([R + "/bin/" + prog, *a], env=environment(over), timeout=limit, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        return r.returncode, r.stdout.decode("utf-8", "replace").replace("\r", "")
    except subprocess.TimeoutExpired:
        return -1, "took more than %d s" % limit


def close_wine():
    """Stops this prefix's Wine gently and leaves the registry written to disk."""
    wine("-k", prog="wineserver", limit=60)
    wine("-w", prog="wineserver", limit=60)


@contextlib.contextmanager
def alone(closed=True):
    """The same lock as in open.sh and ready.sh: waits for an app that is opening or for a Wine that is being prepared, and they wait for this."""
    os.makedirs(CACHE, exist_ok=True)
    with open(CACHE + "/menu.lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if closed and is_open():
            die("STOP: save and close Office first")
        yield


def is_open():
    for d in glob.glob("/proc/[0-9]*"):
        try:
            if re.search(("(%s)\\.EXE" % "|".join(x[2] for x in APPS)).encode(), read(d + "/cmdline", "rb"), re.I) and ("WINEPREFIX=" + P).encode() in read(d + "/environ", "rb").split(b"\0"):
                return True
        except OSError:
            continue
    return False


def value(key, name):
    """Value stored in the registry (with Wine stopped), without the quotes, or None."""
    hive, k = key.split("\\", 1)
    try:
        t = read(P + ("/user.reg" if hive == "HKCU" else "/system.reg"))
    except OSError:
        return None
    m = re.search(r"(?mi)^\[%s\][^\n]*\n((?:(?!\[).*\n?)*)" % re.escape(k.replace("\\", "\\\\")), t)
    v = re.search(r"(?mi)^%s=(.*)$" % ("@" if name == "" else re.escape('"%s"' % name.replace("\\", "\\\\"))), m[1]) if m else None
    return v[1].strip().strip('"').replace("\\\\", "\\") if v else None


def register(items):
    """items: [(key, name, value str|int)]. Writes everything at once through a .reg file; returns what did not stay."""
    full = {"HKCU": "HKEY_CURRENT_USER", "HKLM": "HKEY_LOCAL_MACHINE"}
    t = "Windows Registry Editor Version 5.00\r\n"
    for key in dict.fromkeys(i[0] for i in items):
        hive, k = key.split("\\", 1)
        t += "\r\n[%s\\%s]\r\n" % (full[hive], k)
        for c, n, v in items:
            if c == key:
                e = lambda s: s.replace("\\", "\\\\").replace('"', '\\"')
                t += "%s=%s\r\n" % ('"%s"' % e(n) if n else "@", "dword:%08x" % v if isinstance(v, int) else '"%s"' % e(v))
    f = P + "/drive_c/office365.reg"
    write(f, b"\xff\xfe" + t.encode("utf-16-le"))
    wine("reg", "import", r"C:\office365.reg")
    close_wine()
    os.remove(f)
    good = lambda c, n, v: value(c, n) == ("dword:%08x" % v if isinstance(v, int) else v)
    missing = [i for i in items if not good(*i)]
    for c, n, v in missing:  # second attempt, one by one
        wine("reg", "add", c, *(["/v", n] if n else ["/ve"]), "/t", "REG_DWORD" if isinstance(v, int) else "REG_SZ", "/d", str(v), "/f")
    if missing:
        close_wine()
    return [i for i in items if not good(*i)]


# ------------------------------------------------------------------ steps
def folders():
    """An older apps menu left ~/.local owned by root; without this check the installation dies halfway with 'Permission denied'."""
    bad = [d for d in (H + x for x in ("/.local", "/.local/share", "/.local/bin", "/.local/share/applications", "/.config", "/.cache")) if os.path.isdir(d) and not os.access(d, os.W_OK)]
    if bad:
        die("STOP: these folders do not belong to your user. Run this once and try again:\n  sudo chown %s: %s" % (os.environ.get("USER") or os.getuid(), " ".join(bad)))


def requirements():
    if os.getuid() == 0 and not os.environ.get("OFFICE365_REHEARSAL"):
        die("STOP: run as the desktop user, without sudo")
    if os.uname().machine != "aarch64" and not os.environ.get("OFFICE365_REHEARSAL"):
        die("STOP: this is for ARM64 (aarch64)")
    missing = [p for p in ("cabextract", "curl", "iconv", "md5sum", "tar", "xz", "unzip", "xdg-mime", "dbus-launch") if not shutil.which(p)]
    r = subprocess.run([sys.executable, "-c", """
import gi
for n, v in (("Adw", "1"), ("Gtk", "4.0"), ("Secret", "1")): gi.require_version(n, v)
import requests"""], capture_output=True, text=True)
    if r.returncode:
        missing.append("python (%s)" % (r.stderr.strip().splitlines() or ["?"])[-1][:90])
    if missing:
        die("STOP: missing packages: %s\nIn Termux: su -c \"sh ~/ubuntu-chroot.sh office\"   or, in Ubuntu as root: bash %s/dependencies.sh" % (", ".join(missing), HERE))
    loc = C["language"].replace("-", "_")
    if not re.search(r"(?mi)^%s\.utf-?8$" % loc, subprocess.run(["locale", "-a"], capture_output=True, text=True).stdout):
        die("STOP: Ubuntu does not have the language %s. Run as root: locale-gen %s.UTF-8" % (loc, loc))
    if not os.environ.get("DISPLAY"):
        die("STOP: run it in a terminal inside the XFCE desktop (the sign-in opens Chrome)")
    free = shutil.disk_usage(H).free / 1e9
    if free < 10 and not installed():
        die("STOP: about 10 GB of free space are needed (there are %.1f GB)" % free)
    if is_open():
        die("STOP: save and close the Office apps first")
    check("packages, language and space", True, "%.0f GB free" % free)


def programs():
    """Copies the launcher, the bridge and the data to ~/.local/share/office365 and creates the office365 command."""
    if os.path.realpath(HERE) != os.path.realpath(DIR):
        for d in ("launcher", "bridge", "data"):
            new = DIR + "/" + d + ".new"
            shutil.rmtree(new, ignore_errors=True)
            shutil.copytree(HERE + "/" + d, new, ignore=shutil.ignore_patterns("__pycache__"))
            if os.path.isdir(DIR + "/" + d):
                shutil.rmtree(DIR + "/" + d)
            os.rename(new, DIR + "/" + d)
        for f in ("office365.py", "install-odt.sh", "dependencies.sh", "runner.json"):
            shutil.copy2(HERE + "/" + f, DIR + "/" + f)
        migrate()
    write(H + "/.local/bin/office365", '#!/bin/sh\nexec python3 "%s/office365.py" "$@"\n' % DIR, 0o755)
    os.makedirs(CACHE, exist_ok=True)
    # Chrome may only be opened by this command (docs/07); if the apps menu has already created it, that one stays
    src = next((x for x in (HERE + "/../scripts/chroot/chrome-launch", HERE + "/../chrome-launch", HERE + "/data/chrome-launch") if os.path.exists(x)), None)
    if src and os.path.realpath(src) != os.path.realpath(DIR + "/data/chrome-launch"):
        shutil.copy2(src, DIR + "/data/chrome-launch")
    if not os.path.exists(CHROME):
        write(CHROME, read(DIR + "/data/chrome-launch"), 0o755)
    check("launcher, sign-in bridge and data", all(os.path.exists(DIR + x) for x in ("/launcher/watchdog.py", "/launcher/names.py", "/bridge/bottles/backend/identity.py", "/data/version.dll", "/data/names.so", "/data/file-dialog")))


def size(*paths):
    """Bytes used on the disk; a file with two names counts once"""
    seen = {}
    for p in paths:
        for q in [p] + [os.path.join(d, n) for d, ds, fs in os.walk(p) for n in ds + fs]:
            try:
                i = os.lstat(q)
                seen[i.st_dev, i.st_ino] = i.st_blocks * 512
            except OSError:
                pass
    return sum(seen.values())


def mb(n):
    return "%.1f GB" % (n / 1e9) if n >= 1e9 else "%d MB" % round(n / 1e6)


def old_runners():
    """Sodas that this installer put in its own folder and that a newer one replaced"""
    d = H + "/.local/share/office365/runners/"
    return [d + n for n in json.loads(read(HERE + "/runner.json")).get("previous", ()) if os.path.isdir(d + n) and not os.path.islink(d + n) and R and os.path.realpath(R) != os.path.realpath(d + n)]


def backup():
    """The Soda to go back to: the first one of the list that is here, wherever this installer or Bottles put it"""
    folders = (H + "/.local/share/office365/runners/", H + "/.local/share/bottles/runners/")
    return next((d + n for n in json.loads(read(HERE + "/runner.json")).get("backup", ()) for d in folders if os.path.exists(d + n + "/bin/wine")), "")


def in_use(folders):
    for c in glob.glob("/proc/[0-9]*/cmdline"):
        try:
            t = read(c, "rb")
        except OSError:
            continue
        if any((x + "/").encode() in t for x in folders):
            return True
    return False


def clean():
    """Deletes what was only needed to install. Everything here can be downloaded again; files that the person gave (--odt, --runner) are not touched."""
    wine_cache = (os.environ.get("XDG_CACHE_HOME") or H + "/.cache") + "/wine/"
    paths = [CACHE + "/odt", CACHE + "/components", CACHE + "/componentes", P + "/drive_c/windows/temp/office-deployment-tool", wine_cache + GECKO[0]]
    paths += [x for n in ("soda-office365-*.zip*", "runner-*", "odt-*") for x in glob.glob(CACHE + "/" + n)]
    paths = [x for x in paths if os.path.lexists(x)]
    n = size(*paths)
    for x in paths:
        shutil.rmtree(x, ignore_errors=True) if os.path.isdir(x) and not os.path.islink(x) else os.remove(x)
    check("installation files", True, "%s deleted" % mb(n) if paths else "none left")
    spare = backup()
    for old, question, default in (([x for x in old_runners() if x != spare], "Delete the previous Soda, which is not used any more (%s, %s)? [Y/n] ", "y"),
                                   ([x for x in old_runners() if x == spare], "Delete the older Soda, kept to go back to it if something gets worse (%s, %s)? [y/N] ", "n")):
        if not old:
            continue
        n, names = size(*old), " and ".join(os.path.basename(x) for x in old)
        if in_use(old):
            say("  the previous Soda is still in use; to delete it later: office365 clean")
            continue
        try:
            a = (input(question % (names, mb(n))).strip().lower() or default) if sys.stdin.isatty() else "no"
        except EOFError:
            a = "no"
        if a in ("y", "yes"):
            for x in old:
                shutil.rmtree(x)
            check("previous Soda", True, "%s deleted" % mb(n))
        else:
            say("  the previous Soda (%s) stays. To delete it: office365 clean%s" % (mb(n), ". To go back to it: office365 soda previous" if old == [spare] else ""))


def clean_if_ready():
    """At the end of install and adjust. The sign-in does not need these files, so an account that is still missing does not keep them here."""
    if complete() and all(c for n, c in RES if n != "Microsoft account"):
        clean()


def space():
    c = P + "/drive_c"
    parts = [("Word, Excel, PowerPoint", [c + "/Program Files/Microsoft Office"]),
             ("cloud fonts", glob.glob(c + "/users/*/AppData/Local/Microsoft/FontCache")),
             ("Click-to-Run (Office needs it)", [c + "/ProgramData/Microsoft/ClickToRun", c + "/Program Files/Common Files/Microsoft Shared/ClickToRun"]),
             ("temporary files", glob.glob(c + "/users/*/AppData/Local/Temp") + glob.glob(c + "/users/*/Temp") + [c + "/windows/temp"])]
    all_, sizes = size(P), [(n, size(*p)) for n, p in parts]
    say("  %-34s %9s" % ("Office and its Windows", mb(all_)))
    for n, v in sizes + [("Windows itself (Wine)", all_ - sum(v for _, v in sizes))]:
        say("    %-32s %9s" % (n, mb(v)))
    say("  %-34s %9s" % ("Soda", mb(size(R))))
    say("  %-34s %9s" % ("logs", mb(size(CACHE))))


def runner(asked):
    info = json.loads(read(HERE + "/runner.json"))
    global R
    if asked and os.path.isdir(asked):
        R = C["runner"] = os.path.abspath(asked)
    if not asked and os.path.basename(R or "") in info.get("previous", ()):  # one that this installer put there; a chosen runner stays
        say("== there is a newer Soda than the installed one")
        close_wine()
        R = ""
    if not (R and os.path.exists(R + "/bin/wine")) or (asked and os.path.isfile(asked)):
        R = ""
        for d in (H + "/.local/share/bottles/runners/", H + "/.local/share/office365/runners/"):
            if not asked and os.path.exists(d + info["name"] + "/bin/wine"):
                R = d + info["name"]
        if not R:
            z = os.path.abspath(asked) if asked else CACHE + "/" + info["file"]
            if not os.path.exists(z):
                say("== downloading the modified Soda (%d MB)" % info["mb"])
                download(info["url"], z, "Soda")
            if not asked and sha(z) != info["sha256"]:
                os.replace(z, z + ".bad")
                die("STOP: the Soda package is not the published one; run again to download it once more")
            t = tempfile.mkdtemp(prefix="runner-", dir=CACHE)
            with zipfile.ZipFile(z) as f:
                f.extractall(t)
            inst = glob.glob(t + "/*/install.sh")
            r = subprocess.run(["bash", inst[0]], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True) if len(inst) == 1 else None
            shutil.rmtree(t)
            m = re.search(r"(?m)^RESULT(?:ADO)?: .*?(/\S+)", r.stdout) if r else None
            if not m:
                die("STOP: the Soda package was not installed: %s" % (r.stdout[-400:] if r else "zip without install.sh"))
            R = m[1]
    C["runner"] = R
    save()
    v = wine("--version")[1].strip()
    check("Soda (Wine + FEX)", v.startswith("wine-"), "%s, %s" % (os.path.basename(R), v))
    if not v.startswith("wine-"):
        die("STOP: Wine did not start. Run: %s/bin/wine --version" % R)
    done = CACHE + "/" + info["file"]
    if os.path.exists(done):   # already installed; it would only take space
        os.remove(done)


def soda(which):
    if which not in ("previous", "newest"):
        die("use: office365 soda previous|newest")
    old = backup()
    if which == "previous" and not old:
        die("STOP: the previous Soda is not here any more. It is in https://github.com/inaciopestana/soda_arm64/releases (install --runner FILE)")
    with alone():
        close_wine()   # each Soda talks only to its own server
        runner(old if which == "previous" else "")
        close_wine()
    ready_now()
    say("RESULT: ok. Office now opens with %s" % os.path.basename(R) + (". To return: office365 soda newest" if which == "previous" else ""))


def odt(asked):
    """Leaves Microsoft's setup.exe in ~/.cache/office365/odt and returns the folder."""
    d = CACHE + "/odt"
    os.makedirs(d, exist_ok=True)
    if not (os.path.exists(d + "/setup.exe") and not asked):
        found = [asked] if asked else sorted(glob.glob(H + "/Downloads/officedeploymenttool*.exe"), key=os.path.getmtime)[-1:]
        if not found:
            say("== downloading Microsoft's Office installer (Office Deployment Tool)")
            errors = []
            for source in ("cdn", "page"):
                try:
                    if source == "cdn":   # the same server Office itself is downloaded from
                        url, arq = ODT_CDN, d + "/setup-new.exe"
                    else:
                        with urllib.request.urlopen(urllib.request.Request(ODT_PAGE, headers={"User-Agent": "Mozilla/5.0"}), timeout=60) as r:
                            m = re.search(r"https://download\.microsoft\.com/[^\"'\\<> ]+officedeploymenttool[^\"'\\<> ]*\.exe", r.read().decode("utf-8", "replace"))
                        if not m:
                            raise OSError("the page has changed")
                        url, arq = m[0], d + "/odt.exe"
                    download(url, arq, "ODT")
                    with open(arq, "rb") as f:
                        if f.read(2) != b"MZ":
                            raise OSError("the file received is not a program")
                    found = [arq]
                    break
                except OSError as e:
                    errors.append("%s: %s" % (source, e))
            if not found:
                die("STOP: could not download the installer (%s).\nDownload it with Chrome from %s and run: office365 install --odt ~/Downloads/officedeploymenttool_....exe" % ("; ".join(errors), ODT_PAGE))
        a = os.path.expanduser(found[0])
        if not os.path.exists(a):
            die("STOP: %s not found" % a)
        t = tempfile.mkdtemp(prefix="odt-", dir=CACHE)
        subprocess.run(["cabextract", "-q", "-d", t, "-F", "setup.exe", a], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        src = t + "/setup.exe" if os.path.exists(t + "/setup.exe") else a if os.path.basename(a).lower() in ("setup.exe", "setup-new.exe") else ""
        if src:
            shutil.copy2(src, d + "/setup.exe")
        shutil.rmtree(t)
        if not src:
            die("STOP: %s is not the Office Deployment Tool" % a)
    left_out = sorted(["Bing", "Groove", "Lync", "OneDrive", "Teams"] + [x[1] for x in APPS if x[0] not in chosen()])
    write(d + "/configuration.xml", """<Configuration>
  <Add OfficeClientEdition="64" Channel="Current" Version="%s">
    <Product ID="O365HomePremRetail">
      <Language ID="%s" />
%s    </Product>
  </Add>
  <Updates Enabled="FALSE" />
  <Display Level="None" AcceptEULA="TRUE" />
</Configuration>
""" % (OFFICE_VERSION, C["language"].lower(), "".join('      <ExcludeApp ID="%s" />\n' % x for x in left_out)))
    check("Microsoft's installer (ODT)", True, "the same one the author used" if sha(d + "/setup.exe") == ODT_AUTHOR else "a different version from the author's")
    return d


def installed():
    """The apps (rows of APPS) that are in the prefix; empty if there is no Office."""
    return [a for a in APPS if os.path.exists(ROOT + "/Office16/" + a[2] + ".EXE")]


def chosen():
    return C.get("apps") or DEFAULT_APPS


def complete():
    return set(chosen()) <= {a[0] for a in installed()}


def titles(rows):
    t = [a[1] for a in rows]
    return " and ".join(filter(None, (", ".join(t[:-1]), t[-1]))) if t else "Office"


def office(odt_folder):
    if os.path.exists(P + "/drive_c") and not os.path.exists(P + "/.office365"):
        die("STOP: %s already exists and was not created by this installer; use --prefix with another folder" % P)
    os.makedirs(P, exist_ok=True)
    open(P + "/.office365", "a").close()
    if not os.path.exists(P + "/system.reg"):
        say("== creating Office's Windows in %s (1 to 3 minutes)" % P.replace(H, "~"))
        wine("wineboot", "-u", over="winemenubuilder=d;mscoree=d;mshtml=d", limit=1200)
        close_wine()
    if not os.path.isdir(P + "/drive_c/windows/syswow64"):
        die("STOP: the prefix was not created properly in %s" % P)
    say("== installing %s %s in %s" % (titles([a for a in APPS if a[0] in chosen()]), OFFICE_VERSION, C["language"]))
    say("   Up to 50% it downloads from Microsoft (about 3 GB; the time depends on your internet). The other half takes about 2 minutes")
    log, st = CACHE + "/install.log", {"n": "0", "t": time.time(), "end": False, "warned": False}

    def watch():
        while not st["end"]:
            time.sleep(15)
            if not st["warned"] and time.time() - st["t"] > 1800:
                st["warned"] = True
                say("  WARNING: stuck at %s%% for 30 min. If you want, cancel with Ctrl+C and run again" % st["n"])
    threading.Thread(target=watch, daemon=True).start()
    p = subprocess.Popen(["bash", HERE + "/install-odt.sh", P, odt_folder, R, *[a[2] for a in APPS if a[0] in chosen()]], env=environment(), stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
    try:
        with open(log, "a") as f:
            f.write("\n##### %s\n" % time.strftime("%Y-%m-%d %H:%M:%S"))
            for b in p.stdout:
                l = re.sub(r"\x1b\[[0-9;]*m", "", b.decode("utf-8", "replace")).rstrip()
                f.write(l + "\n")
                f.flush()
                m = re.search(r"total progress is now (\d+)", l)
                if m and m[1] != st["n"]:
                    st.update(n=m[1], t=time.time())
                    say("  %s  %s%%" % (time.strftime("%H:%M"), m[1]))
                elif not m and re.match(r"==>|\[error\]|\[warning\]|setup\.exe finished|\d+:.*(failure|Error)", l):
                    say("  " + mask(l)[:200])
        p.wait()
    except KeyboardInterrupt:
        p.terminate()
        close_wine()
        die("cancelled; run again to continue")
    st["end"] = True
    close_wine()
    if not complete():
        die("STOP: Office did not finish installing; see %s" % log.replace(H, "~"))
    check(titles(installed()), True, "version %s" % version())


def version():
    return value(r"HKLM\Software\Microsoft\Office\ClickToRun\Configuration", "VersionToReport") or "?"


def embedded_browser():
    """The Sign in button of Office 2108 opens a page inside Office itself: it needs mshtml with Wine Gecko."""
    def ready():
        t = read(P + "/system.reg")
        return bool(re.search(r"\[Software\\\\Wine\\\\MSHTML\\\\[\d.]+\][^\[]*?\"GeckoPath\"=\"[^\"]+\"", t)) and "clsid\\\\{25336920-03f9-11cf-8fd0-00aa00686f13}\\\\inprocserver32]" in t.lower()
    if not ready():
        # puts the package where Wine looks before asking, so that no window needs a click
        g = (os.environ.get("XDG_CACHE_HOME") or H + "/.cache") + "/wine/" + GECKO[0]
        try:
            if not os.path.exists(g):
                os.makedirs(os.path.dirname(g), exist_ok=True)
                download(GECKO[1] + GECKO[0], g, "Wine Gecko")
            if sha(g) != GECKO[2]:
                os.remove(g)
                raise OSError("the file is not the expected one")
        except OSError as e:
            say("  Wine Gecko: %s. If a window asks to install it, accept" % e)
        wine("regsvr32", "/s", "mshtml.dll")
        wine(r"C:\windows\syswow64\regsvr32.exe", "/s", "mshtml.dll")
        wine("control.exe", "appwiz.cpl", "install_gecko", limit=900)
        close_wine()
    check("embedded browser (Gecko)", ready())


def games(on):
    """Game controllers: Wine looks for them many times per second, all the time, and Office has no use for them"""
    return [(GAMES, "Enable SDL", int(on)), (GAMES, "DisableInput", int(not on)), (GAMES, "DisableHidraw", int(not on))]


def settings():
    """Everything that is registry or a file of the prefix. The reasons are in docs/11."""
    items = [(r"HKCU\Control Panel\Desktop", "LogPixels", int(C["dpi"])),
             (r"HKCU\Software\Wine\WineBrowser", "Browsers", CHROME),
             # menus and boxes: antialiased text like the rest of Office, without the color fringes of old ClearType (docs/11)
             (r"HKCU\Software\Wine\Fonts", "SmoothText", "Y" if C.get("smooth", True) else "N"),
             *games(C.get("controllers", False)),
             ("HKCU\\" + COMMON + r"\LanguageResources", "PreferredEditingLanguage", C["language"]),
             ("HKCU\\" + COMMON + r"\LanguageResources", "PreviousPreferredEditingLanguage", C["language"])]
    # cloud folders extension: without this entry Office does not save to OneDrive
    dlls = [os.path.join(d, n) for d, _, ns in os.walk(ROOT) for n in ns if n.lower() == "wxpnse.dll" and "x86" not in d.lower()]
    if dlls:
        w = "C:" + max(dlls, key=os.path.getsize)[len(P + "/drive_c"):].replace("/", "\\")
        k = r"HKLM\Software\Classes\CLSID" + "\\" + WXPNSE
        items += [(k, "", "Microsoft Office Namespace Extension"), (k + r"\InprocServer32", "", w), (k + r"\InprocServer32", "ThreadingModel", "Apartment"), (k + r"\ShellFolder", "Attributes", 0xf0040149)]
    # check mark of the AutoSave button (U+E10B): it only exists in Segoe UI Symbol, which does not come with Wine
    segoe = value(r"HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts", "Segoe UI Symbol (TrueType)")
    if not segoe:
        write(glob.glob(P + "/drive_c/[wW]indows/[fF]onts")[0] + "/" + FONT, read(DIR + "/data/" + FONT, "rb"))
        items += [(r"HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts", FONT_NAME + " (TrueType)", FONT),
                  (r"HKCU\Software\Wine\Fonts\Replacements", "Segoe UI Symbol", FONT_NAME)]
    items += interface_font()
    ui = composition(C["composition"], only_items=True)
    missing = register(items + ui)
    names = {i[0] for i in missing}
    check("scale, language and links in Chrome", not any(n.startswith("HKCU") and "Fonts" not in n for n in names), "%d%%, %s" % (int(C["dpi"]) * 100 // 96, C["language"]))
    check("OneDrive folders when saving (WXPNSE)", bool(dlls) and not any(WXPNSE in n for n in names))
    check("AutoSave symbol", not any("Fonts" in n for n in names))
    if GAMES in names:
        say("  note: Wine still looks for game controllers; it only costs a little battery")
    check("window composition", not any("WindowsRuntime" in n for n in names), "windows.ui " + ("validated with 2108" if ui and "2108" in ui[0][2] else "of the runner"))
    guard()


def composition(which, only_items=False):
    """2108: the windows.ui validated with Office 2108; new: the runner's own, with the scrolling and animation fixes made for 2105."""
    other = R + "/share/office365/windows.ui.2108.dll"
    dll = "windows.ui.dll"
    if which == "2108" and os.path.exists(other):
        dll = "windows.ui.2108.dll"
        if not os.path.exists(S32 + "/" + dll) or sha(S32 + "/" + dll) != sha(other):
            write(S32 + "/" + dll, read(other, "rb"))
    items = [(r"HKLM\Software\Microsoft\WindowsRuntime\ActivatableClassId" + "\\" + c, "DllPath", "C:\\windows\\system32\\" + dll) for c in UI_CLASSES]
    if only_items:
        return items
    if which not in ("2108", "new"):
        die("use: office365 composition 2108|new")
    with alone():
        C["composition"] = which
        save()
        close_wine()
        say("RESULT: %s, Office now uses %s" % ("MISSING" if register(items) else "ok", dll))
    ready_now()


def guard():
    """Our version.dll: works around a rare crash of AppV while opening. It is only turned on if Office's code is the known one and the test passes."""
    apps = [a[2] + ".EXE" for a in installed()]
    key = r"HKCU\Software\Wine\AppDefaults\%s\DllOverrides"
    ok = False
    for n in os.listdir(ROOT + "/Office16"):
        if n.lower() == "appvisvsubsystems64.dll":
            d = read(ROOT + "/Office16/" + n, "rb")
            i = d.find(bytes.fromhex("c64308014883c4205bc3"), 0xC5574)
            ok = i == 0xC5574 and d[i - 0x24:i - 0x1b] == bytes.fromhex("40534883ec20488bd9")
    if not ok:
        return check("guard against crashes while opening", False, "this version of Office has different code; it goes without it", required=False)
    target, ours = S32 + "/version.dll", read(DIR + "/data/version.dll", "rb")
    if not os.path.exists(target) or read(target, "rb") != ours:
        if os.path.exists(target) and not re.search(rb"guard2108|protecao2108", read(target, "rb")):
            shutil.copy2(target, CACHE + "/version.dll.original")
        write(target, ours, 0o644)
    t = P + "/drive_c/guard-test"
    os.makedirs(t, exist_ok=True)
    for n in ("guard-test.exe", "AppVIsvSubsystems64.dll"):
        shutil.copy2(DIR + "/data/guard-test/" + n, t + "/" + n)
    missing = register([(key % a, "version", "native,builtin") for a in apps + ["guard-test.exe"]])
    rc, _ = wine(r"C:\guard-test\guard-test.exe", limit=180)
    close_wine()
    shutil.rmtree(t, ignore_errors=True)
    good = rc == 77 and not missing
    if not good:
        for a in apps:
            wine("reg", "delete", key % a, "/v", "version", "/f")
        close_wine()
    check("guard against crashes while opening", good, "200 of 200 in the test" if good else "the test failed (code %s); turned off" % rc, required=False)


# ------------------------------------------------------------------ first opening
def addresses_ready():
    """Did Office already store Microsoft's list of addresses? Without it, the Sign in button has nowhere to go and does nothing."""
    return bool(re.search(r"WebServiceCache\\\\AllUsers\\\\officeclient\.microsoft\.com\\\\config16--lcid=", read(P + "/user.reg"), re.I))


def first_opening():
    """Opens an app once and closes it, so that Office fetches that list now. The name of the server that gives it sometimes leads to one
    that does not answer; then Word gave up after 30 s and Sign in did nothing. launcher/names.py finds one that answers first (docs/11)."""
    if addresses_ready():
        return check("Office ready for the sign-in", True)
    app = installed()[0]
    folder = P + "/drive_c/users/*/AppData/Local/Microsoft/Office/16.0/WebServiceCache/AllUsers/officeclient.microsoft.com/*"
    wait, flag = int(os.environ.get("OFFICE365_WAIT", "75")), CACHE + "/stopping"
    say("== preparing the first opening: %s opens by itself and closes in less than 1 minute. Do not use it yet" % app[1])
    notify("%s opens by itself for a moment and closes. Do not use it yet" % app[1])
    for attempt in range(3):
        names = subprocess.run([sys.executable, DIR + "/launcher/names.py", "60"], env=environment(), stdin=subprocess.DEVNULL)
        if names.returncode:
            say("   no server of Microsoft's list answers now (is the network on?); trying anyway")
        before = set(glob.glob(folder))
        with open(CACHE + "/prepare.log", "a") as f:
            p = subprocess.Popen(["bash", DIR + "/launcher/begin.sh", app[2]], stdin=subprocess.DEVNULL, stdout=f, stderr=f, start_new_session=True)
        t = time.time()
        while time.time() - t < wait and p.poll() is None and not any(os.path.getsize(x) > 50000 for x in set(glob.glob(folder)) - before):
            time.sleep(1)
        time.sleep(min(8, wait))      # lets it finish opening and write the registry
        write(flag, "")               # the watchdog does not treat this as a crash
        wine("taskkill", "/IM", app[2] + ".EXE", limit=20)
        time.sleep(min(4, wait))
        close_wine()
        try:
            p.wait(30)
        except subprocess.TimeoutExpired:
            pass
        os.remove(flag)
        if addresses_ready():
            break
        if attempt < 2:
            say("   the list of addresses did not arrive; trying again...")
    good = addresses_ready()
    check("Office ready for the sign-in", good, "" if good else "if Sign in does nothing in %s, close it and open it again" % app[1], required=False)


# ------------------------------------------------------------------ account
def ctx():
    return hashlib.sha256(P.encode()).hexdigest()


def vault():
    """ok, locked or absent. Never shows the contents."""
    import gi
    gi.require_version("Secret", "1")
    from gi.repository import GLib, Secret
    get = lambda s: Secret.Collection.for_alias_sync(s, "default", Secret.CollectionFlags.NONE, None)
    try:
        s = Secret.Service.get_sync(Secret.ServiceFlags.OPEN_SESSION | Secret.ServiceFlags.LOAD_COLLECTIONS, None)
        c = get(s)
        if c is None:
            say("  there is no password vault yet; a window will open to create it (blank password = no password, as on the author's tablet)")
            c = Secret.Collection.create_sync(s, "Default keyring", "default", Secret.CollectionCreateFlags.NONE, None)
        if c is not None and c.get_locked():
            say("  the vault is locked; if a window asks for the keyring password, type it")
            s.unlock_sync([c], None)
            c = get(s)
    except GLib.Error as e:
        say("  vault: " + mask(e.message)[:150])
        return "absent"
    return "absent" if c is None else "locked" if c.get_locked() else "ok"


def account(sign_in=True):
    if subprocess.run(["bash", DIR + "/launcher/launch.sh", "--register"]).returncode:
        return check("Microsoft account", False, "the return address of the sign-in was not registered")
    if vault() != "ok":
        return check("Microsoft account", False, "the Linux password vault did not open; see docs/08")
    os.environ["IDENTITY_MSA_TICKET"] = "1"
    sys.path.insert(0, DIR + "/bridge")
    sys.dont_write_bytecode = True
    errors, sys.stderr = sys.stderr, open(os.devnull, "w")  # the bridge's internal text gets in the way
    from bottles.backend import identity as i
    store = i.SecretTokenStore(ctx())

    def test():
        for e in SCOPES:
            try:
                i.MicrosoftIdentityProvider(store).get_token(i._MSA_CLIENT, "consumers", e, "")
            except i.AuthenticationError as x:
                return mask(x)[:150]
        return "" if store.accounts(i._MSA_CLIENT, "consumers") else "the account did not stay in the vault"
    try:
        error = test() if store.load(i._MSA_CLIENT, "") else "no account yet"
        if error and sign_in and "token endpoint failed" not in error:
            say("  opening Chrome for you to sign in to your Microsoft account. At the end, allow it to open the link (xdg-open)")
            i.MicrosoftIdentityProvider(store).authorize(i._MSA_CLIENT, "consumers", MAIN_SCOPE, "")
            error = test()
    except i.AuthenticationError as x:
        error = mask(x)[:150]
    finally:
        sys.stderr = errors
    return check("Microsoft account", not error, error or "tickets ok")


# ------------------------------------------------------------------ menu and files
def png(w, h, rows):
    def part(n, d):
        return struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + part(b"IDAT", zlib.compress(b"".join(b"\0" + l for l in rows), 9)) + part(b"IEND", b"")


def icons(arq, which=0):
    """{size: png} of one icon of an installed program. which: position, or -number, as Windows writes it in DefaultIcon; the first is the app's own."""
    d = read(arq, "rb")
    o = struct.unpack_from("<I", d, 0x3c)[0]
    if d[:2] != b"MZ" or d[o:o + 4] != b"PE\0\0":
        return {}
    n, t = struct.unpack_from("<H", d, o + 6)[0], struct.unpack_from("<H", d, o + 20)[0]
    dirs = o + 24 + (112 if struct.unpack_from("<H", d, o + 24)[0] == 0x20b else 96)
    sec = [struct.unpack_from("<IIII", d, o + 24 + t + 40 * i + 8) for i in range(n)]

    def off(rva):
        for vs, va, rs, ro in sec:
            if va <= rva < va + max(vs, rs):
                return rva - va + ro
        raise ValueError(rva)
    rva = struct.unpack_from("<I", d, dirs + 16)[0]
    if not rva:
        return {}
    r = off(rva)

    def entries(p):
        a, b = struct.unpack_from("<HH", d, r + p + 12)
        return [struct.unpack_from("<II", d, r + p + 16 + 8 * i) for i in range(a + b)]

    def data(p):  # first language
        while p & 0x80000000:
            p = entries(p & 0x7fffffff)[0][1]
        a, size = struct.unpack_from("<II", d, r + p)
        return d[off(a):off(a) + size]
    kinds = {i: p & 0x7fffffff for i, p in entries(0) if not i & 0x80000000}
    if 14 not in kinds or 3 not in kinds:
        return {}
    single, out = dict(entries(kinds[3])), {}
    groups = entries(kinds[14])
    if which < 0:
        groups, which = [g for g in groups if g[0] == -which], 0
    if which >= len(groups):
        return {}
    group = data(groups[which][1])
    for i in range(struct.unpack_from("<H", group, 4)[0]):
        ident = struct.unpack_from("<HIH", group, 6 + 14 * i + 6)[2]
        if ident not in single:
            continue
        b = data(single[ident])
        if b[:8] == b"\x89PNG\r\n\x1a\n":
            w, h = struct.unpack_from(">II", b, 16)
            if w == h:
                out[w] = b
            continue
        head, w, h, _, bits, comp = struct.unpack_from("<IiiHHI", b)
        h //= 2
        if bits != 32 or comp or w != h or len(b) < head + w * h * 4 or w in out:
            continue
        rows = []
        for y in range(h - 1, -1, -1):
            l = bytearray(b[head + y * w * 4:head + (y + 1) * w * 4])
            l[0::4], l[2::4] = l[2::4], l[0::4]
            rows.append(bytes(l))
        out[w] = png(w, h, rows)
    return out


ICON_SIZES = (16, 22, 24, 32, 36, 48, 64, 72, 96, 128, 192, 256, 512)  # of the hicolor theme


def icon_files(extra):
    return [f for f in glob.glob(ROOT + "/[vV][fF][sS]/[wW]indows/[iI]nstaller/*/*") if os.path.basename(f).lower() == extra]


def put_icons(name, app, extra):
    for f in icon_files(extra) + [ROOT + "/Office16/" + app + ".EXE"]:
        try:
            ic = icons(f)
        except (OSError, ValueError, struct.error, IndexError):
            ic = {}
        good = [t for t in sorted(ic) if t in ICON_SIZES]
        if good and max(good) >= 48:
            for t in good:
                write(DATA + "/icons/hicolor/%dx%d/apps/office365-%s.png" % (t, t, name), ic[t], 0o644)
            return "office365-" + name
    return {"word": "x-office-document", "excel": "x-office-spreadsheet", "powerpoint": "x-office-presentation"}.get(name, "applications-office")


def theme_folders(theme):
    """[(folder, size)] where an icon theme keeps the icons of files."""
    r, part = [], None
    for l in read(theme + "/index.theme").splitlines():
        m = re.match(r"\s*\[(.+)\]\s*$", l)
        if m:
            part = {}
            if re.search(r"(^|/)mimetypes(/|$)", m[1]) and "symbolic" not in m[1]:
                r.append((m[1], part))
        elif part is not None and "=" in l:
            k, v = l.split("=", 1)
            part[k.strip().lower()] = v.strip()
    num = lambda p, k: int(p[k]) if p.get(k, "").isdigit() else 0
    return [(d, num(p, "size") * (num(p, "scale") or 1) if p.get("type", "").lower() != "scalable" else 0) for d, p in r]


def file_icons():
    """doc, docx, xls, xlsx, ppt, pptx (and the macro, template and slide show variants) get in Thunar, on the desktop and in every program the icons
    that Windows shows. They come out of the installed Office. The desktop asks its icon theme first, and only then the common folder, so each
    theme gets links with a name of our own: the theme's files are not touched, and changing the theme keeps the icons."""
    base = DATA + "/icons"
    said = {}
    try:
        t = read(P + "/system.reg")
        for m in re.finditer(r'(?mi)^\[Software\\\\(?:Microsoft\\\\Office\\\\ClickToRun\\\\REGISTRY\\\\MACHINE\\\\Software\\\\)?Classes\\\\((?:Word|Excel|PowerPoint)\.[\w.]+)'
                             r'\\\\DefaultIcon\][^\n]*\n(?:[#"][^\n]*\n)*@=[^\n]*?([\w]+\.exe)[^\n,]*,(-?\d+)"', t):
            said.setdefault(m[1].lower(), (m[2].lower(), int(m[3])))
        del t
    except OSError:
        pass
    themes = {}
    for d in ("/usr/share/icons", "/usr/local/share/icons", base):
        for f in glob.glob(d + "/*/index.theme"):
            n = os.path.basename(os.path.dirname(f))
            if n not in ("hicolor", "default"):
                themes[n] = theme_folders(os.path.dirname(f))
    done, xml = [], []
    for name, _, _, extra, _ in installed():
        for ext, kind, mime, at in FILES.get(name, ()):
            ic = {}
            for exe, which in ([said[kind.lower()]] if kind.lower() in said else []) + ([(extra, at)] if at is not None else []):
                for f in icon_files(exe) if not ic else ():
                    try:
                        ic = icons(f, which)
                    except (OSError, ValueError, struct.error, IndexError):
                        ic = {}
                    if ic and max(ic) >= 48:
                        break
                    ic = {}
            if not ic:
                continue
            icon, big = "office365-file-" + ext, max(ic)
            for s in ICON_SIZES:
                if s in ic:
                    write(base + "/hicolor/%dx%d/mimetypes/%s.png" % (s, s, icon), ic[s], 0o644)
            write(base + "/hicolor/scalable/mimetypes/%s.svg" % icon,  # the largest one, for the sizes that Office does not have
                  '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d"><image width="%d" height="%d" xlink:href="data:image/png;base64,%s"/></svg>\n'
                  % ((big,) * 6 + (base64.b64encode(ic[big]).decode(),)), 0o644)
            for theme, places in themes.items():
                for sub, s in places:
                    end = ".png" if s in ic and s in ICON_SIZES else ".svg"
                    link = "%s/%s/%s/%s" % (base, theme, sub, icon)
                    os.makedirs(os.path.dirname(link), exist_ok=True)
                    for e in (".png", ".svg"):
                        if os.path.lexists(link + e):
                            os.remove(link + e)
                    source = base + "/hicolor/" + ("%dx%d" % (s, s) if end == ".png" else "scalable") + "/mimetypes/" + icon + end
                    os.symlink(os.path.relpath(source, os.path.dirname(link)), link + end)
            done.append(ext)
            xml.append('  <mime-type type="%s">\n    <icon name="%s"/>\n  </mime-type>\n' % (mime, icon))
    f = DATA + "/mime/packages/office365-icons.xml"
    text = '<?xml version="1.0" encoding="UTF-8"?>\n<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">\n%s</mime-info>\n' % "".join(xml)
    if xml and not (os.path.exists(f) and read(f) == text):
        write(f, text, 0o644)
        subprocess.run(["update-mime-database", DATA + "/mime"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        said["new"] = 1
    wanted = [f[0] for a in installed() for f in FILES.get(a[0], ()) if f[3] is not None]
    check("Office icons on doc, xls and ppt files", set(wanted) <= set(done), ", ".join(done) or "none found in the installed Office", required=False)
    if "new" in said:
        say("   (they appear in Thunar and on the desktop from the next time you open the desktop)")


def suite_icon():
    """Microsoft 365 icon of the menu folder: public domain at Wikimedia Commons, but a Microsoft trademark, so it is downloaded and not kept in the
    repository. Without it the menu uses the icon theme's own."""
    target = DATA + "/icons/hicolor/scalable/apps/office365-suite.svg"
    try:
        if not (os.path.exists(target) and sha(target) == SUITE_ICON[1]):
            q = urllib.request.Request(SUITE_ICON[0], headers={"User-Agent": "Office365_on_ARM64_Termux (https://github.com/inaciopestana/Office365_on_ARM64_Termux)"})
            with urllib.request.urlopen(q, timeout=20) as r:
                b = r.read(1 << 20)
            if hashlib.sha256(b).hexdigest() != SUITE_ICON[1]:
                raise OSError("not the expected file")
            write(target, b, 0o644)
        return "office365-suite"
    except OSError as e:
        say("   the Microsoft 365 icon was not downloaded (%s); the menu uses another one" % mask(e)[:80])
        return "applications-office"


def menu():
    other = DATA + "/applications/office365-word.desktop"
    if os.path.exists(other) and "office365-abrir" in read(other):
        return check("Office 365 menu", False, "there is already a menu of another installation (menu365.py); left as it is", required=False)
    lines = []
    for name, title, app, extra, text in installed():
        icon = put_icons(name, app, extra)
        base = "[Desktop Entry]\nType=Application\nVersion=1.0\nName=%s\nComment=%s\nExec=bash \"%s/launcher/%s\" %s%s\nIcon=%s\nTerminal=false\nStartupNotify=true\n"
        write(DATA + "/applications/office365-%s.desktop" % name, base % (title, text, DIR, "open.sh", app, "", icon)
              + "StartupWMClass=steam_app_office365-%s\nCategories=X-Office365;\n" % app.lower(), 0o644)      # the class: launcher/begin.sh
        write(DATA + "/applications/office365-open-%s.desktop" % name, base % (title, text, DIR, "open-file.sh", app, " %F", icon)
              + "NoDisplay=true\nMimeType=%s;\n" % ";".join(TYPES[name][0] + TYPES[name][1]), 0o644)
        lines.append("            <Filename>office365-%s.desktop</Filename>" % name)
    pt = C["language"].startswith("pt")
    write(DATA + "/applications/office365-settings.desktop", "[Desktop Entry]\nType=Application\nVersion=1.0\nName=%s\nComment=%s\nExec=python3 \"%s/launcher/settings.py\"\n"
          "Icon=preferences-system\nTerminal=false\nStartupNotify=true\nStartupWMClass=office365-settings\nCategories=X-Office365;\n" % (
          "Configurações do Office" if pt else "Office settings", "Opções do Word, do Excel e do PowerPoint" if pt else "Options of Word, Excel and PowerPoint", DIR), 0o644)
    last = "            <Filename>office365-settings.desktop</Filename>"
    write(DATA + "/desktop-directories/office365.directory", "[Desktop Entry]\nType=Directory\nVersion=1.0\nName=Office 365\nComment=%s\nIcon=%s\n" % (titles(installed()), suite_icon()), 0o644)
    write(CONFIG + "/menus/applications-merged/office365.menu", """<!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN"
  "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd">
<Menu>
    <Name>Xfce</Name>
    <Menu>
        <Name>Office 365</Name>
        <Directory>office365.directory</Directory>
        <Include>
%s
        </Include>
        <Layout>
%s
        </Layout>
    </Menu>
</Menu>
""" % ("\n".join(lines + [last]), "\n".join(lines + ["            <Separator/>", last])), 0o644)
    if shutil.which("update-desktop-database"):
        subprocess.run(["update-desktop-database", DATA + "/applications"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    check("Office 365 menu", True, "applications menu > Office 365")


def defaults():
    """doc/docx, xls/xlsx and ppt/pptx open in Office with a double click."""
    f = CONFIG + "/mimeapps.list"
    r, new = [[None, []]], {t: "office365-open-%s.desktop" % a[0] for a in installed() for t in TYPES[a[0]][0]}
    for l in (read(f).splitlines() if os.path.exists(f) else []):
        m = re.match(r"\s*\[(.*)\]\s*$", l)
        if m:
            r.append([m[1], []])
        else:
            r[-1][1].append(l)
    if not any(s == "Default Applications" for s, _ in r):
        r.append(["Default Applications", []])
    done = False
    for s, ls in r:
        if s == "Default Applications":
            ls[:] = [l for l in ls if l.split("=", 1)[0].strip() not in new]
            if not done:
                while ls and not ls[-1].strip():
                    ls.pop()
                ls += ["%s=%s" % kv for kv in new.items()] + [""]
                done = True
    if os.path.exists(f) and not os.path.exists(f + ".before-office365"):
        shutil.copy2(f, f + ".before-office365")
    write(f, "\n".join(l for s, ls in r for l in (["[%s]" % s] if s is not None else []) + ls).strip("\n") + "\n")
    check("double click opens doc, xls and ppt", all("%s=%s" % kv in read(f) for kv in new.items()))


def not_defaults():
    """The opposite: these files go back to the program that opened them before Office, if there was one."""
    f = CONFIG + "/mimeapps.list"
    types = [t for a in APPS for t in TYPES[a[0]][0]]
    old, section, out = {}, "", []
    for l in read(f + ".before-office365").splitlines() if os.path.exists(f + ".before-office365") else []:
        section = l.strip() if l.strip().startswith("[") else section
        if section == "[Default Applications]" and l.split("=", 1)[0].strip() in types and "office365-" not in l:
            old[l.split("=", 1)[0].strip()] = l
    for l in read(f).splitlines() if os.path.exists(f) else []:
        section = l.strip() if l.strip().startswith("[") else section
        t = l.split("=", 1)[0].strip()
        if section == "[Default Applications]" and t in types and "office365-open-" in l:
            if t in old:
                out.append(old[t])
        else:
            out.append(l)
    write(f, "\n".join(out).strip("\n") + "\n")


def defaults_on():
    f = CONFIG + "/mimeapps.list"
    return os.path.exists(f) and bool(re.search(r"(?m)^[^=\n]+=office365-open-", read(f)))


# ------------------------------------------------------------------ cloud fonts
WINDOWS10 = set("""arial|arial black|bahnschrift|calibri|calibri light|cambria|cambria math|candara|candara light|comic sans ms|consolas|constantia|corbel|corbel light|
courier new|ebrima|franklin gothic|franklin gothic medium|gabriola|gadugi|georgia|impact|ink free|javanese text|leelawadee ui|lucida sans unicode|malgun gothic|
microsoft himalaya|microsoft jhenghei|microsoft jhenghei ui|microsoft new tai lue|microsoft phagspa|microsoft sans serif|microsoft tai le|microsoft yahei|microsoft yahei ui|
microsoft yi baiti|mingliu-extb|pmingliu-extb|mingliu_hkscs-extb|mongolian baiti|ms gothic|ms pgothic|ms ui gothic|mv boli|myanmar text|nirmala ui|palatino linotype|
segoe print|segoe script|segoe ui|segoe ui black|segoe ui emoji|segoe ui historic|segoe ui symbol|simsun|nsimsun|simsun-extb|sylfaen|symbol|tahoma|times new roman|
trebuchet ms|verdana|webdings|wingdings|yu gothic|yu gothic ui|sitka banner|sitka display|sitka heading|sitka small|sitka subheading|sitka text""".replace("\n", "").split("|"))


def valid_font(d):
    if d[:4] == b"ttcf":
        return len(d) > 200
    if d[:4] not in (b"\0\1\0\0", b"OTTO", b"true") or len(d) < 200:
        return False
    return all(sum(struct.unpack_from(">II", d, 12 + 16 * i + 8)) <= len(d) for i in range(struct.unpack_from(">H", d, 4)[0]))


def font_names(d):
    """Family, style and full name inside a font file (Windows names in English)."""
    names = {}
    if d[:4] == b"\0\1\0\0" and valid_font(d):
        for i in range(struct.unpack_from(">H", d, 4)[0]):
            tag, _, o, _ = struct.unpack_from(">4sIII", d, 12 + 16 * i)
            if tag == b"name":
                n, s = struct.unpack_from(">HH", d, o + 2)
                for j in range(n):
                    plat, enc, lang, name, size, at = struct.unpack_from(">6H", d, o + 6 + 12 * j)
                    if (plat, lang) == (3, 0x409) and name in (1, 2, 4):
                        names[name] = d[o + s + at:o + s + at + size].decode("utf-16-be", "replace")
    return names.get(1), names.get(2), names.get(4)


def interface_font():
    """Menus and boxes are drawn with GDI, which only knows the fonts of Windows/Fonts; the rest of Office finds Segoe UI among the cloud
    fonts that Office itself downloaded. With another font in the menus the letters go down and their lower part is cut (docs/11).
    Copies Segoe UI, inside this prefix, and returns the registry entries that are missing."""
    key, items = r"HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts", []
    folder = (glob.glob(P + "/drive_c/[wW]indows/[fF]onts") or [""])[0]
    for f in sorted(glob.glob(P + "/drive_c/users/*/AppData/Local/Microsoft/FontCache/*/CloudFonts/Segoe UI*/*.ttf")) if folder else ():
        try:
            family, style, full = font_names(read(f, "rb"))
        except (OSError, struct.error):
            continue
        if family not in ("Segoe UI", "Segoe UI Light", "Segoe UI Semilight", "Segoe UI Semibold") or not full:
            continue
        name = "office365-" + re.sub(r"[^a-z]+", "-", full.lower()).strip("-") + ".ttf"
        if value(key, full + " (TrueType)") or any(i[1] == full + " (TrueType)" for i in items):
            continue
        shutil.copyfile(f, folder + "/" + name)
        items.append((key, full + " (TrueType)", name))
    return items


def interface_font_update():
    with alone(closed=False):
        items = interface_font() if installed() and not is_open() else []
        if items:
            register(items)
            say("Segoe UI is now used in the menus too (%d styles)" % len(items))
    if items:
        ready_now()


def notify(text):
    if shutil.which("notify-send"):
        subprocess.run(["notify-send", "-i", "applications-office", "Office 365", text], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def fonts_auto():
    """Called by the watchdog when an app is closed: downloads once the fonts chosen at installation (--fonts)."""
    which, mark = C.get("fonts"), DIR + "/fonts-ready"
    if which not in ("windows", "all") or os.path.exists(mark) and read(mark).strip() in (which, "all"):
        return interface_font_update()
    os.makedirs(CACHE, exist_ok=True)
    lock = open(CACHE + "/fonts.lock", "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return say("the fonts are already being downloaded")
    try:
        fonts(which, auto=True)
        write(mark, which + "\n")
    finally:
        interface_font_update()


def fonts(which, auto=False):
    import concurrent.futures as cf
    if which == "auto":
        return fonts_auto()
    if which not in ("status", "windows", "all"):
        die("use: office365 fonts status|windows|all")
    dirs = [d for d in glob.glob(P + "/drive_c/users/*/AppData/Local/Microsoft/FontCache/*") if re.search(r"/\d+$", d) and os.path.isdir(d)]
    lists = [f for d in dirs for f in glob.glob(d + "/**/*", recursive=True) if re.match(r"listall.*\.json$", os.path.basename(f), re.I) and os.path.getsize(f) > 1000]
    if not lists:
        die("STOP: Office has not downloaded the catalogue yet. Open Word with internet, choose in the list a font with the cloud icon, close it and run again")
    newest = max(lists, key=os.path.getmtime)
    b = re.match(r".*/FontCache/\d+", newest)[0]
    d = read(newest, "rb")
    j = json.loads(d.decode("utf-16" if d[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-8-sig"))
    every = {}

    def walk(o, fam):
        if isinstance(o, dict):
            fam = o["f"] if isinstance(o.get("f"), str) else fam
            i = str(o.get("id", ""))
            if fam and re.fullmatch(r"\d{8,14}", i):
                t = str(o.get("t", "")).lower().strip(".")
                every[i] = (fam, i, t if t in ("ttf", "ttc", "otf") else "ttf", str(o.get("dn") or o.get("gn") or fam))
            o = list(o.values())
        if isinstance(o, list):
            for v in o:
                if isinstance(v, (dict, list)):
                    walk(v, fam)
    walk(j, None)
    v = "%s.%s" % (j.get("MajorVersion"), j.get("MinorVersion"))
    path = lambda f: "%s/CloudFonts/%s/%s.%s" % (b, f[0], f[1], f[2])
    disk = [f for f in glob.glob(b + "/CloudFonts/*/*.*") if re.search(r"/\d{8,14}\.(ttf|ttc|otf)$", f, re.I)]
    known = {path(x).lower() for x in every.values()}
    match = [f for f in disk if f.lower() in known]
    if not re.fullmatch(r"\d+\.\d+", v) or len(match) < len(disk) * 0.6 or len(match) < 3 and os.path.basename(b) != "4":  # FontCache/4: the place seen in 2108
        die("STOP: I need to see where Office keeps the fonts: use in Word about 3 fonts with the cloud icon and run again (version %s, %d on disk, %d recognised)" % (v, len(disk), len(match)))
    win = [f for f in every.values() if f[0].lower() in WINDOWS10 or f[3].lower() in WINDOWS10]
    for name, fs in (("windows", win), ("all", list(every.values()))):
        say("%-8s %4d fonts, %d missing" % (name, len(fs), sum(not os.path.exists(path(f)) for f in fs)))
    if which == "status":
        return
    todo = [f for f in (win if which == "windows" else every.values()) if not os.path.exists(path(f))]
    os.environ["RES_OPTIONS"] = "single-request-reopen timeout:1 attempts:4"

    def get(i):
        for n in range(4):
            try:
                with urllib.request.urlopen(urllib.request.Request("https://fs.microsoft.com/fs/%s/rawguids/%s" % (v, i), headers={"User-Agent": "Mozilla/5.0"}), timeout=60) as r:
                    return r.read()
            except OSError:
                if n == 3:
                    raise
                time.sleep(1 + 2 * n)
    if todo and match:
        small = min(match, key=os.path.getsize)
        try:
            proof = get(re.search(r"(\d+)\.\w+$", small)[1])
        except OSError as e:
            die("STOP: Microsoft's font server did not answer (%s)" % e)
        if proof != read(small, "rb"):
            die("STOP: the test font is not the one Office stored; nothing was downloaded")
    if todo and auto:
        notify("Downloading %d Office fonts in the background" % len(todo))

    def one(f):
        if halted:
            raise OSError(halted[0])
        if shutil.disk_usage(b).free < 2 << 30:
            halted.append("less than 2 GB free")
            raise OSError(halted[0])
        x = get(f[1])
        if not valid_font(x):
            raise OSError("not a font")
        write(path(f), x, 0o644)
    bad, halted, n, t = [], [], 0, time.time()
    with cf.ThreadPoolExecutor(6) as ex:
        ts = {ex.submit(one, f): f for f in todo}
        for x in cf.as_completed(ts):
            n += 1
            if x.exception():
                bad.append(ts[x][3])
                if len(bad) == n == 12 and not halted:
                    halted.append("Microsoft's font server did not answer")
            if time.time() - t > 5 or n == len(todo):
                t = time.time()
                say("  %d of %d" % (n, len(todo)))
    if bad:
        die("RESULT: %d did not come (%s). %s" % (len(bad), halted[0] if halted else ", ".join(bad[:6]), "It will try again when an app is closed" if auto else "Run again"))
    say("RESULT: ok. Close and open Word")
    if todo and auto:
        notify("Fonts ready: they appear the next time you open Word")


# ------------------------------------------------------------------ commands
def summary(ok="open it from the Office 365 menu or with: office365 word"):
    bad = [n for n, c in RES if not c]
    say("RESULT: " + ("ok, " + ok if not bad else "MISSING: " + ", ".join(bad)))
    sys.exit(1 if bad else 0)


def terms(a):
    """Microsoft's installer runs without a window; the one who accepts the terms is the person, here."""
    if installed() or a.accept_terms or C.get("terms"):
        return
    early = read(TERMS).strip() if os.path.exists(TERMS) else ""
    if re.fullmatch(r"\d{4}-\d\d-\d\d", early):
        say("Microsoft's terms (https://www.microsoft.com/useterms): you accepted them at the beginning, on %s." % early)
        C["terms"] = early
        save()
        os.remove(TERMS)
        return
    say("Office belongs to Microsoft and needs your own Microsoft 365 subscription.")
    say("Terms: https://www.microsoft.com/useterms")
    try:
        r = input("Have you read and do you accept Microsoft's terms for Office? [y/N] ").strip().lower() if sys.stdin.isatty() else ""
    except EOFError:
        r = ""
    if r not in ("y", "yes"):
        die("STOP: Office is not installed without accepting the terms. To answer, run in a terminal: python3 %s install" % os.path.realpath(__file__).replace(H, "~"))
    C["terms"] = time.strftime("%Y-%m-%d")
    save()


def ask_apps():
    """Which apps: only asked the first time, in a terminal, if --apps was not given."""
    if installed() or C.get("apps") or not sys.stdin.isatty():
        return
    say("Which Office apps do you want?")
    say("  " + "   ".join("%d %s" % (i, a[1]) for i, a in enumerate(APPS, 1)) + "     (4 to 7 were never tested here)")
    try:
        r = input("Numbers separated by commas [1,2,3]: ").strip()
    except EOFError:
        r = ""
    C["apps"] = pick_apps(r or "1,2,3")


def install(a):
    say("== Office 365 on Ubuntu ARM64: %s, prefix %s" % (C["language"], P.replace(H, "~")))
    with alone(closed=False):       # a ready.sh that had already begun ends; the next ones see this program and stay away
        pass
    C.setdefault("fonts", "all")
    folders()
    ask_apps()
    terms(a)
    requirements()
    programs()
    runner(os.path.expanduser(a.runner) if a.runner else "")
    save()
    if not complete():
        office(odt(a.odt))
    else:
        check(titles(installed()), True, "version %s" % version())
    close_wine()
    embedded_browser()
    settings()
    if not a.no_menu:
        menu()
        file_icons()
        if not a.no_defaults and C.get("double_click", True):
            defaults()
    first_opening()
    if not a.no_account:
        account()
    if not ready_off():
        ready_login()
    for f in ("office365-setup.desktop", "office365-instalar.desktop"):  # done: the desktop does not need to open the installer again
        if all(c for _, c in RES) and os.path.exists(H + "/.config/autostart/" + f):
            os.remove(H + "/.config/autostart/" + f)
    say("Now open Word from the Office 365 menu, click Sign in and type the same account: it is the last step (docs/10).")
    if C["fonts"] != "none":
        say("Office's cloud fonts (%s) are downloaded by themselves after you close the first app." % ("all, about 1.5 GB" if C["fonts"] == "all" else C["fonts"]))
    clean_if_ready()
    ready_now()
    summary()


def adjust(a):
    if not installed():
        die("STOP: Office is not installed in %s; use: office365 install" % P)
    with alone():
        pass
    folders()
    programs()
    runner(os.path.expanduser(a.runner) if a.runner else "")
    save()
    close_wine()
    embedded_browser()
    settings()
    if not a.no_menu:
        menu()
        file_icons()
        if not a.no_defaults and C.get("double_click", True):
            defaults()
    if not a.no_account:
        account(sign_in=False)
    if not ready_off():
        ready_login()
    clean_if_ready()
    ready_now()
    summary()


def status():
    say("prefix       %s" % P.replace(H, "~"))
    say("runner       %s" % (R.replace(H, "~") or "none"))
    if not installed():
        return say("Office       not installed; use: office365 install")
    say("Office       %s, %s, language %s, scale %d%%%s" % (titles(installed()), version(), C["language"], int(C["dpi"]) * 100 // 96, ", open now" if is_open() else ""))
    ready("status")
    say("composition  %s" % (value(r"HKLM\Software\Microsoft\WindowsRuntime\ActivatableClassId\Windows.UI.Composition.Compositor", "DllPath") or "?"))
    say("guard        %s" % ("on" if value(r"HKCU\Software\Wine\AppDefaults\%s.EXE\DllOverrides" % installed()[0][2], "version") else "off"))
    for name, text in (("opening-*.log", "openings recorded"), ("crash-*.log", "crashes while opening"), ("repair-*.txt", "openings in which the guard acted")):
        say("%-12s %d %s" % ("", len(glob.glob(CACHE + "/" + name)), text))
    say("logs in %s" % CACHE.replace(H, "~"))


def open_app(app, files):
    code = next(a[2] for a in APPS if a[0] == app)
    if app not in [a[0] for a in installed()]:
        die("STOP: %s is not installed; use: office365 install --apps %s" % (app, ",".join([a[0] for a in installed()] + [app])))
    if files:
        os.execvp("bash", ["bash", DIR + "/launcher/open-file.sh", code, *files])
    os.execvp("bash", ["bash", DIR + "/launcher/open.sh", code])


def ready_file():
    return H + "/.config/autostart/office365-ready.desktop"


def ready_off():
    """Did the person turn it off?"""
    return os.path.exists(os.path.dirname(CONF) + "/ready-off")


def ready_now():
    """Wine ready for the next app (launcher/ready.sh), in the background. It does nothing with an app open, or if it was turned off."""
    if complete() and not ready_off():
        subprocess.Popen(["bash", DIR + "/launcher/ready.sh", "now"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)


def ready_login():
    """The same, when the desktop opens"""
    write(ready_file(), "[Desktop Entry]\nType=Application\nName=Office 365, ready to open\nComment=Word, Excel and PowerPoint open sooner. To turn it off: office365 ready off\n"
          "Exec=bash \"%s/launcher/ready.sh\" login\nIcon=office365-suite\nNoDisplay=true\nX-GNOME-Autostart-enabled=true\n" % DIR, 0o644)


def ready(which):
    if which not in ("on", "off", "status"):
        die("use: office365 ready on|off|status")
    off = os.path.dirname(CONF) + "/ready-off"
    there = lambda: subprocess.run(["bash", DIR + "/launcher/ready-state.sh"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0
    if which == "status":
        try:
            last = read(CACHE + "/ready.log").strip().split("\n")[-1]
        except OSError:
            last = ""
        now = ", waiting for an app" if there() and not is_open() else ", " + last if last.startswith("not now") and not is_open() else ""
        return say("ready        " + ("off" if ready_off() else "on" + now))
    if which == "off":
        write(off, "")
        if os.path.exists(ready_file()):
            os.remove(ready_file())
        subprocess.run(["bash", DIR + "/launcher/ready.sh", "end"])
        return say("RESULT: ok. Wine starts when you open an app, and ends with it")
    if os.path.exists(off):
        os.remove(off)
    ready_login()
    if is_open():
        return say("RESULT: ok. It counts from when you close the apps that are open now")
    say("getting ready...")
    subprocess.run(["bash", DIR + "/launcher/ready.sh", "now"])
    say("RESULT: ok, ready" if there() else "RESULT: MISSING: it did not start; see %s/ready.log" % CACHE.replace(H, "~"))


def stop():
    if is_open() and sys.stdin.isatty() and input("Office is open; anything not saved will be lost. Stop it? [y/N] ").strip().lower() not in ("y", "yes"):
        die("cancelled")
    flag = CACHE + "/stopping"  # the watchdog does not treat this as a crash
    write(flag, "")
    write(CACHE + "/stopped", "")       # ready.sh leaves it stopped, until an app or the desktop is opened
    close_wine()
    subprocess.run(["bash", DIR + "/launcher/launch.sh", "--stop"])
    time.sleep(3)
    os.remove(flag)


def log(which):
    if which not in ("on", "off"):
        die("use: office365 log on|off")
    with alone():
        close_wine()
        missing = register([("HKCU\\" + COMMON + r"\Logging", "EnableLogging", int(which == "on"))])
    ready_now()
    say("RESULT: %s. The files are in %s/drive_c/users/*/AppData/Local/Temp/Diagnostics (they may contain your data; do not publish them)" % ("MISSING" if missing else "ok", P.replace(H, "~")))


def choice(cmd, which, values, closed=False):
    if which not in values:
        die("use: office365 %s %s" % (cmd, "|".join(values)))
    if closed and is_open():
        die("STOP: save and close Office first")


def written(items):
    """Options that live in the registry: with Wine stopped, and ready again afterwards"""
    with alone():
        close_wine()
        save()
        missing = register(items)
    ready_now()
    say("RESULT: " + ("MISSING: it was not written" if missing else "ok"))
    sys.exit(1 if missing else 0)


def double_click(which):
    choice("double-click", which, ("on", "off"))
    C["double_click"] = which == "on"
    save()
    defaults() if which == "on" else not_defaults()
    say("RESULT: ok")


def scale(which):
    choice("scale", which, ("100", "125", "150", "175", "200"), closed=True)
    C["dpi"] = int(which) * 96 // 100
    written([(r"HKCU\Control Panel\Desktop", "LogPixels", C["dpi"])])


def smooth_letters(which):
    choice("smooth-letters", which, ("on", "off"), closed=True)
    C["smooth"] = which == "on"
    written([(r"HKCU\Software\Wine\Fonts", "SmoothText", "Y" if C["smooth"] else "N")])


def controllers(which):
    choice("controllers", which, ("on", "off"), closed=True)
    C["controllers"] = which == "on"
    written(games(C["controllers"]))


def cloud_fonts(which):
    choice("cloud-fonts", which, ("all", "windows", "none"))
    C["fonts"] = which
    save()
    if which != "none":     # as the watchdog does when an app closes; it stops by itself if Office has no list of fonts yet
        with open(CACHE + "/fonts.log", "ab") as f:
            subprocess.Popen([sys.executable, DIR + "/office365.py", "fonts", "auto"], stdin=subprocess.DEVNULL, stdout=f, stderr=f, start_new_session=True)
    say("RESULT: ok. The fonts that are already here stay" + ("" if which == "none" else "; the missing ones are downloaded in the background"))


def state():
    """What the settings window shows"""
    info = json.loads(read(HERE + "/runner.json"))
    return {"ready": not ready_off(), "file-window": not os.path.exists(os.path.dirname(CONF) + "/file-window-wine"), "double-click": defaults_on(),
            "scale": str(int(C["dpi"]) * 100 // 96), "smooth-letters": value(r"HKCU\Software\Wine\Fonts", "SmoothText") != "N", "cloud-fonts": C.get("fonts", "none"),
            "soda": "newest" if os.path.basename(R) == info["name"] else "previous" if os.path.basename(R) in info.get("previous", []) + info.get("backup", []) else "other",
            "soda-there": bool(backup()),
            "controllers": value(GAMES, "Enable SDL") != "dword:00000000", "log": value("HKCU\\" + COMMON + r"\Logging", "EnableLogging") == "dword:00000001"}


def file_window(which):
    """begin.sh and the command wine look for this file."""
    if which not in ("ubuntu", "wine"):
        die("use: office365 file-window ubuntu|wine")
    off = os.path.dirname(CONF) + "/file-window-wine"
    if which == "wine":
        write(off, "")
    elif os.path.exists(off):
        os.remove(off)
    say("RESULT: ok, files are opened and saved in the window of %s%s" % (which.capitalize(), "; it counts from the next time that Office is closed and opened" if is_open() else ""))


OPTIONS = {"fonts": fonts, "composition": composition, "log": log, "soda": soda, "file-window": file_window, "ready": ready, "double-click": double_click, "scale": scale,
           "smooth-letters": smooth_letters, "cloud-fonts": cloud_fonts, "controllers": controllers}


def main():
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help", "help"):
        say(__doc__ % ())
        return
    cmd, rest = sys.argv[1], sys.argv[2:]
    if cmd in [a[0] for a in APPS]:
        load()
        open_app(cmd, rest)
    ap = argparse.ArgumentParser(prog="office365 " + cmd)
    if cmd in ("install", "adjust"):
        for o in ("--language", "--odt", "--runner", "--prefix", "--apps"):
            ap.add_argument(o)
        ap.add_argument("--dpi", type=int, choices=(96, 120, 144, 168, 192))
        ap.add_argument("--fonts", choices=("all", "windows", "none"))
        for o in ("--no-account", "--no-menu", "--no-defaults", "--accept-terms"):
            ap.add_argument(o, action="store_true")
    elif cmd in OPTIONS:
        ap.add_argument("which")
    elif cmd not in ("account", "status", "stop", "clean", "settings"):
        die("unknown command: %s\n%s" % (cmd, __doc__ % ()))
    a = ap.parse_args(rest)
    load(a)
    if cmd in ("install", "adjust"):
        {"install": install, "adjust": adjust}[cmd](a)
    elif cmd == "account":
        account()
        summary("the account is stored")
    elif cmd == "clean":
        if not complete():
            die("STOP: the installation has not finished; it still needs these files")
        clean()
        space()
    elif cmd in OPTIONS:
        if not installed():
            die("STOP: Office is not installed; use: office365 install")
        OPTIONS[cmd](a.which)
    elif cmd == "settings":
        os.execv(sys.executable, [sys.executable, DIR + "/launcher/settings.py"])
    else:
        {"status": status, "stop": stop}[cmd]()


if __name__ == "__main__":
    main()
