#!/data/data/com.termux/files/usr/bin/sh
# How long each stage of the installation took and how much space it uses, read from the logs and file dates.
# It only reads: nothing is changed or deleted. Run it in Termux, without su:
#     sh scripts/termux/install-report.sh
# The report goes to the screen and to Download/install-report.txt (no names, e-mails or document names in it).
#     sh scripts/termux/install-report.sh --look      also packs the XFCE look (panel, wallpaper, scale, shortcuts) of any OTHER
#                                                     Ubuntu folder found in /data/local into Download/xfce-look.tar.gz
#     sh scripts/termux/install-report.sh --sign-in   only what Office wrote about signing in, opening by opening, to
#                                                     Download/sign-in-report.txt (e-mails, names and ids are removed)
#     sh scripts/termux/install-report.sh --network   for one minute, asks for and connects to the servers Word needs to sign in; says
#                                                     which addresses do not answer, to Download/network-report.txt
set -u
TBIN=/data/data/com.termux/files/usr/bin; TH=/data/data/com.termux/files
ROOT_DIR=/data/local/ubuntu; R=$ROOT_DIR/rootfs
if [ "${1:-}" != --as-root ]; then
  case "${PREFIX:-}" in */com.termux/*) ;; *) echo "ERROR: run this inside Termux"; exit 1 ;; esac
  exec su -c "sh $(cd "$(dirname "$0")" && pwd)/$(basename "$0") --as-root ${1:-}"
fi
[ "$(id -u)" = 0 ] || { echo "ERROR: no root"; exit 1; }
unset LD_PRELOAD; PATH=$TBIN:/system/bin:$PATH; export PATH
BB=$TBIN/busybox; [ -x "$BB" ] || BB=/system/bin/toybox
[ -x "$R/usr/bin/python3" ] || { echo "ERROR: no Ubuntu with python3 in $R"; exit 1; }
U=$(cat "$ROOT_DIR/user" 2>/dev/null || echo root); UH=/home/$U
for DEST in /storage/emulated/0/Download /data/media/0/Download "$TH/home"; do [ -d "$DEST" ] && [ -w "$DEST" ] && break; done
OUT=$DEST/install-report.txt

mb() { # mb <folder> [du options]: MB used on the disk, staying in the same file system
  p=$1; shift; [ -e "$p" ] || { echo 0; return; }
  "$TBIN/du" -xsm "$@" "$p" 2>/dev/null | "$TBIN/tail" -n1 | "$TBIN/cut" -f1
}
line() { printf '  %-44s %7s MB\n' "$1" "$2"; }
mt() { "$TBIN/stat" -c %Y "$1" 2>/dev/null || echo 0; }
sizes() {
  echo "== SPACE USED (MB on disk; $(date '+%Y-%m-%d %H:%M'))"
  c=$(mb "$R" --exclude="$R/mnt" --exclude="$R/proc" --exclude="$R/sys" --exclude="$R/dev" --exclude="$R/tmp" --exclude="$R/run")
  t=$(mb "$TH")
  line "Ubuntu (whole chroot)" "$c"
  line "  /usr (programs)" "$(mb "$R/usr")"
  line "  /opt (Chrome and others)" "$(mb "$R/opt")"
  line "  /var" "$(mb "$R/var")"
  line "    of it, downloaded .deb packages" "$(mb "$R/var/cache/apt")"
  h=$R$UH
  line "  home folder" "$(mb "$h" --exclude="$h/sdcard" --exclude="$h/ext")"
  line "    Office and its Windows prefix" "$(mb "$h/.wine-office365")"
  line "      of it, cloud fonts" "$(for f in "$h"/.wine-office365/drive_c/users/*/AppData/Local/Microsoft/FontCache; do mb "$f"; done | "$TBIN/tail" -n1)"
  line "    Soda and the launcher" "$(mb "$h/.local/share/office365")"
  line "    .cache" "$(mb "$h/.cache")"
  line "Termux (packages and home)" "$t"
  line "  downloads kept in ~/ubuntu-dl" "$(mb "$TH/home/ubuntu-dl")"
  line "  this repository" "$(mb "$TH/home/Office365_on_ARM64_Termux")"
  line "Termux:X11 app" "$(for a in /data/app/*/com.termux.x11-*; do mb "$a"; done | "$TBIN/tail" -n1)"
  line "TOTAL (Ubuntu + Termux)" "$((c + t))"
  df -h /data 2>/dev/null | "$TBIN/tail" -n1
}

PY=$(cat <<'PYEOF'
import glob, os, re, sys, time
from datetime import datetime as D
H, facts = sys.argv[1], dict(a.split("=", 1) for a in sys.argv[2:])
f_ = lambda t: time.strftime("%H:%M:%S", time.localtime(t)) if t else "?"
d_ = lambda s: "%dm%02ds" % (s // 60, s % 60)
def rd(p, enc="utf-8"):
    try:
        with open(p, "rb") as f: return f.read().decode(enc, "replace")
    except OSError: return ""
def mask(v):
    v = re.sub(r"[\w.+-]+(@|%40)[\w.-]+", "<email>", v)
    v = re.sub(r"\b[0-9A-Fa-f]{16}\b", "<id>", v)
    v = re.sub(r"[A-Za-z0-9+/=_%!*$~-]{44,}", "<long>", v)
    return re.sub(r"(?i)(users[\\/]+)[^\\/\s\"]+", r"\1<user>", v)
def apt(text, title):
    print("\n== %s (each line: start, time spent INSTALLING; downloads are not included)" % title)
    tot = {}; last = 0
    kinds = (("mesa-vulkan-drivers", "Mesa"), (" sudo nano", "base packages"), (" xfce4 ", "XFCE"), ("gnome-themes-extra", "theme"), ("cabextract", "Office dependencies"),
<<<<<<< HEAD
             ("google-chrome", "Chrome"), ("claude-desktop", "Claude"), ("zapfast", "ZapFast"), ("upgrade", "upgrade"))
=======
             ("google-chrome", "Chrome"), ("claude-desktop", "Claude"), ("zapfast", "ZapFast"), ("rclone", "OneDrive folder"), ("upgrade", "upgrade"))
>>>>>>> main
    for b in text.split("\n\n"):
        g = dict(l.split(": ", 1) for l in b.strip().splitlines() if ": " in l)
        try: a, z = (D.strptime(g[k], "%Y-%m-%d  %H:%M:%S").timestamp() for k in ("Start-Date", "End-Date"))
        except (KeyError, ValueError): continue
        cmd = " ".join(w for w in g.get("Commandline", "").split() if not w.startswith("-") and w not in ("apt-get", "install", "apt"))
        if image and a < image: continue   # packages that came inside Ubuntu's image
        n = sum(len(re.findall(r"\([^)]*\)", g.get(k, ""))) for k in ("Install", "Upgrade", "Reinstall"))
        kind = next((v for k, v in kinds if k in " " + g.get("Commandline", "") + " "), "apps/other")
        print("  %s %8s  idle before %8s  %4d pkgs  %-20s %s" % (time.strftime("%d/%m ", time.localtime(a)) + f_(a), d_(z - a), d_(a - last) if last else "-", n, kind, mask(cmd)[:70]))
        tot[kind] = tot.get(kind, 0) + z - a; last = z
    print("  sum: " + ", ".join("%s %s" % (k, d_(v)) for k, v in tot.items()))
def span(root, limit=400000):
    lo = hi = n = 0
    for d, ds, fs in os.walk(root):
        for x in fs + ds:
            try: c = os.lstat(os.path.join(d, x)).st_ctime
            except OSError: continue
            n += 1; lo = min(lo or c, c); hi = max(hi, c)
    return lo, hi, n
image = 0
if facts.get("termux"): apt(facts["termux"], "TERMUX PACKAGES")
image = int(facts.get("user", 0)) - 86400 if facts.get("user", "0").isdigit() else 0
apt(rd("/var/log/apt/history.log"), "UBUNTU PACKAGES")
print("\n== OTHER STEPS (from file dates)")
F = {k: int(v) for k, v in facts.items() if v.isdigit()}
print("  rootfs downloaded %s, Mesa ready %s, rootfs extracted %s (extraction <= %s), Ubuntu stage finished %s" % (
    f_(F.get("rootfs")), f_(F.get("mesa")), f_(F.get("user")), d_(max(0, F.get("user", 0) - F.get("mesa", 0))), f_(F.get("done"))))
for d in glob.glob(H + "/.local/share/office365/runners/*") + glob.glob(H + "/.local/share/bottles/runners/*"):
    lo, hi, n = span(d); print("  Soda unpacked             %s -> %s  %s  (%d files)" % (f_(lo), f_(hi), d_(hi - lo), n))
P = H + "/.wine-office365"; C = P + "/drive_c"
def one(p):
    try: return os.stat(p).st_mtime
    except OSError: return 0
print("  prefix created            %s -> %s" % (f_(one(P + "/.office365")), f_(one(P + "/.update-timestamp"))))
for name, sub in (("Office program files", "/Program Files/Microsoft Office/root"), ("Gecko (32 bits)", "/windows/syswow64/gecko"), ("Gecko (64 bits)", "/windows/system32/gecko")):
    lo, hi, n = span(C + sub); print("  %-25s %s -> %s  %s  (%d files)" % (name, f_(lo), f_(hi), d_(hi - lo), n))
for p in sorted(glob.glob(H + "/.cache/wine/*") + glob.glob(H + "/.cache/office365/componen*/*") + glob.glob(H + "/.cache/office365/odt/*"), key=one): print("  file %s  %s  %d KB" % (f_(one(p)), os.path.basename(p), os.path.getsize(p) // 1024))
for n in ("instalacao.log", "install.log"):
    t = rd(H + "/.cache/office365/" + n)
    for l in re.findall(r"(?m)^#####.*|^==>.*|^\[(?:erro|error|aviso|warning)\].*|^setup\.exe .*", t): print("  %s: %s" % (n, mask(l)[:150]))
print("\n== OFFICE INSTALLER (its own log)")
for p in sorted(glob.glob(C + "/users/*/AppData/Local/Temp/*-????????-????*.log") + glob.glob(C + "/windows/[tT]emp/*-????????-????*.log"), key=one):
    b = open(p, "rb").read(); t = b.decode("utf-16" if b[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-16-le" if b[1:2] == b"\0" else "utf-8", "replace")
    rows = []; prog = {}; cats = {}; tasks = {}
    for l in t.splitlines():
        m = re.match(r"(\d\d/\d\d/\d{4} \d\d:\d\d:\d\d)\.?\d*\t(.*)", l)
        if not m: continue
        try: s = D.strptime(m[1], "%m/%d/%Y %H:%M:%S").timestamp()
        except ValueError: continue
        rows.append(s)
        q = re.search(r"total progress is now (\d+)", l)
        if q: prog.setdefault(int(q[1]), s)
        for k in set(re.findall(r"\bT(?:ask|ASK)[A-Za-z]{4,}", l)): a = tasks.setdefault(k, [s, s, 0]); a[1] = s; a[2] += 1
        c = m[2].split("\t")
        if len(c) > 4: a = cats.setdefault((c[2] + "/" + c[3]).strip()[:60], [s, s, 0]); a[1] = s; a[2] += 1
    if len(rows) < 30: continue
    print("  log with %d lines: %s -> %s  %s" % (len(rows), f_(rows[0]), f_(rows[-1]), d_(rows[-1] - rows[0])))
    if prog: print("    percent: " + "  ".join("%d%%=%s" % (k, f_(v)) for k, v in sorted(prog.items()) if k % 5 == 0 or k > 97))
    for ti, dd in (("tasks", tasks), ("areas", cats)):
        for k, (a, z, n) in sorted(dd.items(), key=lambda x: -(x[1][1] - x[1][0]))[:14]: print("    %-5s %s -> %s  %7s  %5d x  %s" % (ti, f_(a), f_(z), d_(z - a), n, mask(k)))
print("\n== WHEN EACH THING ENTERED THE WINDOWS REGISTRY")
for hive in ("system.reg", "user.reg"):
    t = rd(P + "/" + hive)
    for pat in (r"Software\\\\Wine\\\\MSHTML", r"Software\\\\Classes\\\\CLSID\\\\\{25336920-03F9-11CF-8FD0-00AA00686F13\}", r"Software\\\\Microsoft\\\\Office\\\\16.0\\\\Common\\\\Identity", r"Software\\\\Microsoft\\\\Office\\\\16.0\\\\Common\\\\Licensing",
                r"Software\\\\Microsoft\\\\Office\\\\16.0\\\\Common\\\\General", r"Software\\\\Wine\\\\WineBrowser", r"Software\\\\Microsoft\\\\Office\\\\16.0\\\\Word\\\\Options"):
        ks = re.findall(r"(?mi)^\[(%s[^\]]*)\] (\d+)" % pat, t)
        if ks: print("  %-10s %-62s keys %3d  first %s  last %s" % (hive, mask(ks[0][0].replace("\\\\", "\\"))[-62:], len(ks), f_(min(int(k[1]) for k in ks)), f_(max(int(k[1]) for k in ks))))
    print("  %-10s GeckoPath: %s" % (hive, "yes" if "GeckoPath" in t else "no"))
print("\n== EACH TIME AN OFFICE APP WAS OPENED")
L = [p for n in ("abertura", "opening", "queda", "crash") for p in glob.glob(H + "/.cache/office365/%s-*.log" % n)]
for p in sorted(L, key=lambda p: re.search(r"\d{8}-\d{6}", p)[0]):
    t = rd(p); s = D.strptime(re.search(r"\d{8}-\d{6}", p)[0], "%Y%m%d-%H%M%S").timestamp(); dl = {x.split("\\")[-1].lower() for x in re.findall(r'Loaded L"([^"]+)"', t)}
    app = next((a for a in ("winword", "excel", "powerpnt") if a + ".exe" in dl), "?")
    print("  %s %s  %s  %-8s dlls %d  %s" % (os.path.basename(p).split("-")[0], f_(s), d_(one(p) - s), app, len(dl), " ".join(x + ("+" if any(y.startswith(x) for y in dl) else "-") for x in ("mshtml", "xul", "ieframe", "jscript", "webview2", "aadwamext", "msoidcli", "onlineid", "windows.security.auth"))))
    er = {}
    for l in re.findall(r"(?mi)^.*?((?:err|warn):(?:mshtml|gecko|jscript|urlmon|wininet|winhttp|secur32|ieframe|ole|combase|onlineid|webauth)\w*:.*)$", t): k = mask(l)[:170]; er[k] = er.get(k, 0) + 1
    for k, n in sorted(er.items(), key=lambda x: -x[1])[:8]: print("      %4d x %s" % (n, k))
for n in ("ponte.log", "bridge.log"):
    er = {}
    for l in rd(H + "/.cache/office365/" + n).splitlines():
        if re.match(r"\[(msa|identity|reserva|backup|cofre|vault|warning|error|info)\]", l): k = mask(l)[:230]; er[k] = er.get(k, 0) + 1
    if er: print("  -- sign-in bridge")
    for k, c in list(er.items())[-22:]: print("      %4d x %s" % (c, k))
for n in ("fontes.log", "fonts.log"):
    t = rd(H + "/.cache/office365/" + n).strip().splitlines()
    if t: print("  -- cloud fonts, last lines: " + " | ".join(mask(x)[:90] for x in t[-4:]) + "  (log at %s)" % f_(one(H + "/.cache/office365/" + n)))
lo, hi, n = span(next(iter(glob.glob(C + "/users/*/AppData/Local/Microsoft/FontCache/*/CloudFonts")), "/none")); print("  cloud fonts on disk: %d files, %s -> %s" % (n, f_(lo), f_(hi)))
for p in glob.glob(H + "/.config/autostart/office365*"): print("  autostart still there: " + os.path.basename(p))
PYEOF
)
PY2=$(cat <<'PYEOF'
import glob, os, re, sys, time
C = sys.argv[1] + "/.wine-office365/drive_c"
def mask(v):
    v = re.sub(r"[\w.+-]+(@|%40)[\w.-]+", "<email>", v)
    v = re.sub(r"\b[0-9A-Fa-f]{16}\b", "<id>", v)
    v = re.sub(r"(?i)(users[\\/]+)[^\\/\s\"]+", r"\1<user>", v)
    v = re.sub(r"(?i)(\"?\w*(?:name|user|email|login|title|account|cid|puid|path|file|url)\w*\"?\s*[:=]\s*\"?)(?!Office\.|https://[\w.]+/?[\"\s])[^\",;}\t]{3,}", r"\1<x>", v)
    return re.sub(r"[A-Za-z0-9+/=_%!*$~-]{44,}", "<long>", v)
want = re.compile(r"(?i)identity|sign.?in|auth|hrd|\bsso|licens|browser|mshtml|catalog|servicemanager|onlineid|wam|connectiv|offline|dialog|error|fail")
for p in sorted(glob.glob(C + "/users/*/AppData/Local/Temp/*-????????-????*.log") + glob.glob(C + "/users/*/AppData/Local/Temp/Diagnostics/*/*.log"), key=os.path.getmtime):
    b = open(p, "rb").read(); t = b.decode("utf-16" if b[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-16-le" if b[1:2] == b"\0" else "utf-8", "replace")
    rows = [l.split("\t") for l in t.splitlines() if re.match(r"\d\d/\d\d/\d{4} ", l)]
    if not re.search(r"(?i)winword|excel|powerpnt", p.split("/")[-2] + " ".join(r[1] for r in rows[:5] if len(r) > 1)): continue
    names = {}
    for r in rows:
        for n in re.findall(r"Office\.[A-Za-z]+(?:\.[A-Za-z0-9]+)+", "\t".join(r)): names[n] = names.get(n, 0) + 1
    print("\n== %s: %d lines, %s -> %s" % (p.split("/")[-2] if "Diagnostics" in p else "Temp", len(rows), rows[0][0][11:19] if rows else "", rows[-1][0][11:19] if rows else ""))
    http = [r for r in rows if re.search(r"LastMileHttpTimings|sendInternal|ErrorCode|unreachable|Config ?Service|ServiceUrlStatus|FetchConfigs|EcsFetch|TmsGetMessageWebCall|Win32Prompt|HrdLoad|SignInDialog|BootSummary", " ".join(r[4:]))]
    print("  network and sign-in lines (%d):" % len(http))
    for r in http[:90]: print("    %s %s" % (r[0][11:23], mask(re.sub(r'"(?:Flags|InternalSequenceNumber|Contract|Activity\.(?:CV|Count|AggMode))":"?[^,]*"?,', "", " ".join(x.strip() for x in r[4:])))[:420]))
    if "--short" in sys.argv: continue
    print("  events: " + ", ".join("%s x%d" % (k, v) if v > 1 else k for k, v in names.items()))
    seen = {}; n = 0
    for r in rows:
        m = " ".join(x.strip() for x in r[4:])
        if not want.search(m): continue
        k = re.sub(r"[0-9A-Fa-f-]{8,}|\d+", "#", m)[:120]; seen[k] = seen.get(k, 0) + 1
        if seen[k] > 2 or n > 140: continue
        n += 1; print("  %s %s" % (r[0][11:19], mask(m)[:330]))
f_ = lambda t: time.strftime("%d/%m %H:%M:%S", time.localtime(t))
print("\n== files of Office's address list")
for d, _, fs in os.walk(sys.argv[1] + "/.wine-office365/drive_c/users"):
    if "WebServiceCache" in d or "/OTele" in d:
        for x in fs: s = os.stat(os.path.join(d, x)); print("  %s %8d  %s" % (f_(s.st_mtime), s.st_size, mask(os.path.join(d, x).split("/Local/")[-1])[:150]))
import struct
print("\n== certificate revocation answers kept by Wine (when each one arrived, until when it is valid)")
for p in sorted(glob.glob(C + "/users/*/AppData/LocalLow/Microsoft/CryptnetUrlCache/Content/*"), key=os.path.getmtime):
    b = open(p, "rb").read(); h = b[23:35]
    print("  %s  %s  %s" % (f_(os.stat(p).st_mtime), os.path.basename(p)[:10], "valid until %s, result %08x" % (f_(struct.unpack("<Q", h[:8])[0] / 1e7 - 11644473600), struct.unpack("<I", h[8:12])[0]) if len(h) == 12 else "%d bytes" % len(b)))
print("== lists and answers in the internet cache")
for d, _, fs in os.walk(C + "/users"):
    if not re.search(r"(?i)inetcache|temporary internet|content\.ie5", d): continue
    for x in fs:
        s = os.stat(os.path.join(d, x))
        if re.search(r"(?i)\.crl|ocsp|pki", x) or s.st_size > 200000: print("  %s %9d bytes  %s" % (f_(s.st_mtime), s.st_size, mask(x)[:80]))
print("== installer: when each opening began and ended")
for p in sorted(glob.glob(sys.argv[1] + "/.cache/office365/opening-*.log")): print("  %s -> %s" % (os.path.basename(p), f_(os.stat(p).st_mtime)))
for hive in ("user.reg", "system.reg"):
    t = open(sys.argv[1] + "/.wine-office365/" + hive, encoding="utf-8", errors="replace").read()
    for pat in (r"Common\\\\Internet", r"Common\\\\ServicesManagerCache", r"SystemCertificates\\\\Root\\\\Certificates", r"NetworkList", r"Common\\\\Identity", r"FirstRun", r"Common\\\\ClientTelemetry"):
        ks = re.findall(r"(?mi)^\[([^\]]*%s[^\]]*)\] (\d+)" % pat, t)
        if ks: print("  %s %-34s %3d keys, %s -> %s" % (hive, pat.replace("\\\\", "/"), len(ks), f_(min(int(k[1]) for k in ks)), f_(max(int(k[1]) for k in ks))))
        if "Internet" in pat:
            for k, s in ks[:14]: print("      %s %s" % (f_(int(s)), mask(re.sub(r"\\+", "/", k))[-120:]))
PYEOF
)
if [ "${2:-}" = --network ]; then
  OUT=$DEST/network-report.txt; ME=$(cd "$(dirname "$0")" && pwd)
  echo "Trying Microsoft's servers for about 1 minute..."
  "$BB" chroot "$R" /bin/su "$U" -c 'exec python3 -I -u -' < "$ME/network-check.py" 2>&1 | "$TBIN/tee" "$OUT"
  chmod 664 "$OUT" 2>/dev/null; echo; echo "Report saved in $OUT"
  exit 0
fi
if [ "${2:-}" = --sign-in ]; then
  OUT=$DEST/sign-in-report.txt
  "$BB" chroot "$R" /usr/bin/env -i LANG=C.UTF-8 PATH=/usr/bin:/bin /usr/bin/python3 -I -c "$PY2" "$UH" --short > "$OUT" 2>&1
  chmod 664 "$OUT"; echo "Saved in $OUT ($(wc -c < "$OUT") bytes)"; ls -l "$DEST/xfce-look.tar.gz" 2>/dev/null; exit 0
fi
report() {
  sizes
  DONE=$ROOT_DIR/installed; [ -e "$DONE" ] || DONE=$ROOT_DIR/instalado
  "$BB" chroot "$R" /usr/bin/env -i LANG=C.UTF-8 PATH=/usr/bin:/bin /usr/bin/python3 -I -c "$PY" "$UH" "rootfs=$(mt "$TH/home/ubuntu-dl/rootfs.tar.gz")" "mesa=$(mt "$TH/home/ubuntu-dl/mesa.tar.gz")" \
    "user=$(mt "$ROOT_DIR/user")" "done=$(mt "$DONE")" "termux=$("$TBIN/tail" -c 60000 "$TH/usr/var/log/apt/history.log" 2>/dev/null)" 2>&1
}
report | "$TBIN/tee" "$OUT"

look() { # the XFCE look of other Ubuntu folders (for example one that was renamed)
  W=$ROOT_DIR/look.$$; n=0
  for d in /data/local/* /data/local/*/*; do
    [ -d "$d/etc/apt" ] && [ -d "$d/home" ] && [ "$d" != "$R" ] || continue
    for h in "$d"/home/*; do
      x=$h/.config/xfce4; [ -f "$x/xfconf/xfce-perchannel-xml/xfce4-panel.xml" ] || continue
      n=$((n + 1)); w=$W/look$n; mkdir -p "$w/xfconf" "$w/wallpaper"
      for c in xsettings xfce4-panel xfwm4 xfce4-desktop thunar xfce4-keyboard-shortcuts xfce4-terminal xfce4-notifyd xfce4-screenshooter keyboards pointers displays; do
        cp "$x/xfconf/xfce-perchannel-xml/$c.xml" "$w/xfconf/" 2>/dev/null
      done
      cp -R "$x/panel" "$w/panel" 2>/dev/null
      cp "$x/terminal/terminalrc" "$w/" 2>/dev/null
      grep -oE 'value="/[^"]+"' "$w/xfconf/xfce4-desktop.xml" 2>/dev/null | cut -d'"' -f2 | sort -u | while read -r i; do
        s=$d$i; case $i in /mnt/sdcard/*) s=/storage/emulated/0/${i#/mnt/sdcard/} ;; /home/*/sdcard/*) s=/storage/emulated/0/${i#/home/*/sdcard/} ;; esac
        [ -f "$s" ] && [ "$(stat -c %s "$s")" -lt 30000000 ] && cp "$s" "$w/wallpaper/" && echo "$i" >> "$w/wallpaper/paths.txt"
      done
    done
  done
  if [ "$n" = 0 ]; then echo "No other Ubuntu folder with XFCE settings in /data/local."
  else "$TBIN/tar" -czf "$DEST/xfce-look.tar.gz" -C "$W" . && echo "XFCE look saved in $DEST/xfce-look.tar.gz:" && ( cd "$W" && find . -type f | sort ); fi
  case $W in "$ROOT_DIR"/look.[0-9]*) [ ! -d "$W" ] || rm -rf "${W:?}" ;; esac
}
[ "${2:-}" != --look ] || { echo; look; }
chmod 664 "$OUT" "$DEST/xfce-look.tar.gz" 2>/dev/null
# with the desktop open, the report also goes to the clipboard
if [ -S "$R/tmp/.X11-unix/X0" ] && [ -x "$R/usr/bin/xclip" ]; then
  "$BB" chroot "$R" /bin/su "$U" -c 'DISPLAY=:0 xclip -selection clipboard >/dev/null 2>&1' < "$OUT" && echo "copied to the clipboard"
fi
echo; echo "Report saved in $OUT"
