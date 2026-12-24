#!/usr/bin/env python3
"""Trial of two things, for the Ubuntu of Office365_on_ARM64_Termux:
  1. Office's black frame: one new file in the installed Soda (the original stays beside it, ending in .r2). Office must be closed for this part.
  2. OneDrive as a folder in Thunar, on demand: installs rclone and the program onedrive-folder, and then you sign in to your account in Chrome.
`undo` puts back the file of Soda and turns the OneDrive folder off. Nothing is deleted in the cloud."""
import hashlib, importlib.util, json, os, shutil, subprocess, sys, tempfile, urllib.request

HERE, SODA = "@HERE@", "@SODA@"
RAW = "https://raw.githubusercontent.com/inaciopestana/"
DRIVER = ("lib/wine/aarch64-unix/winex11.so", "@DRIVER@")
FILES = {"onedrive-folder": "@FOLDER@", "open-file.sh": "@OPEN@"}
RCLONE = ("https://github.com/rclone/rclone/releases/download/v1.76.1/rclone-v1.76.1-linux-arm64.deb", "9265560cfed1f2aad3f1db645cc807df1d635e7d0db276343f1f5d3dd94b9163")
H = os.path.expanduser("~"); D = H + "/.local/share/office365"; BIN = "/usr/local/bin/onedrive-folder"


def say(t):
    print(t, flush=True)


def get(url, digest, name):
    r = urllib.request.urlopen(url, timeout=90); total = int(r.headers.get("Content-Length") or 0); b = b""; told = -10
    while True:
        c = r.read(1 << 18)
        if not c:
            break
        b += c
        if total > 5 << 20 and len(b) * 100 // total >= told + 10:
            told = len(b) * 100 // total // 10 * 10; say("  %s %3d%% of %d MB" % (name, told, total >> 20))
    if hashlib.sha256(b).hexdigest() != digest:
        sys.exit("STOP: %s arrived incomplete. Run it again." % name)
    return b


def frame(undo):
    say("== 1. Office's black frame")
    try:
        c = json.load(open(H + "/.config/office365/config.json")); R = c["runner"]
    except (OSError, KeyError, ValueError):
        return say("  Office is not installed here; skipped")
    p = R + "/" + DRIVER[0]
    if not R.endswith("dffb6b6-aarch64"):
        return say("  skipped: this part is for the second Soda (r2) and the installed one is %s" % os.path.basename(R))
    spec = importlib.util.spec_from_file_location("office365", D + "/office365.py"); o = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True; spec.loader.exec_module(o); o.C.update(c); o.P, o.R = c["prefix"], R
    if o.is_open():
        return say("  SKIPPED: Word, Excel or PowerPoint is open. Save, close it and run this again for this part.")
    if not undo and hashlib.sha256(open(p, "rb").read()).hexdigest() == DRIVER[1]:
        return say("  already done")
    new = open(p + ".r2", "rb").read() if undo and os.path.exists(p + ".r2") else None if undo else get(RAW + "soda_arm64/" + SODA + "/new/" + DRIVER[0], DRIVER[1], "winex11.so")
    if new is None:
        return say("  nothing to undo")
    subprocess.run([sys.executable, D + "/office365.py", "stop"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
    if not undo and not os.path.exists(p + ".r2"):
        shutil.copy2(p, p + ".r2.new"); os.replace(p + ".r2.new", p + ".r2")
    with open(p + ".new", "wb") as f:
        f.write(new)
    os.chmod(p + ".new", os.stat(p).st_mode & 0o777); os.replace(p + ".new", p)
    say("  ok: %s" % ("the original file is back" if undo else "open Word again to see it"))


def sudo(*a):
    r = subprocess.run(["sudo", *a], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.returncode:
        sys.exit("STOP: sudo %s\n%s" % (" ".join(a)[:80], r.stdout[-600:]))


def onedrive(undo):
    say("== 2. OneDrive in Thunar")
    if undo:
        if os.path.exists(BIN):
            subprocess.run([BIN, "stop"], stdin=subprocess.DEVNULL)
            for f in ("autostart", ):
                q = H + "/.config/%s/onedrive-folder.desktop" % f
                if os.path.exists(q):
                    os.remove(q)
            say("  the folder is off and does not open by itself any more. To forget the sign-in too: onedrive-folder remove")
        return
    t = tempfile.mkdtemp()
    try:
        for n, d in FILES.items():
            with open(t + "/" + n, "wb") as f:
                f.write(get(RAW + "Office365_on_ARM64_Termux/" + HERE + "/.github/revtest/" + n, d, n))
        v = subprocess.run(["dpkg-query", "-W", "-f=${Version}", "rclone"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True).stdout
        if v != "1.76.1":
            with open(t + "/rclone.deb", "wb") as f:
                f.write(get(*RCLONE, "rclone"))
            sudo("dpkg", "-i", t + "/rclone.deb")
        sudo("install", "-m", "755", t + "/onedrive-folder", BIN)
        if os.path.exists(D + "/launcher/open-file.sh"):
            shutil.copy(t + "/open-file.sh", D + "/launcher/open-file.sh.new"); os.replace(D + "/launcher/open-file.sh.new", D + "/launcher/open-file.sh")
    finally:
        shutil.rmtree(t, ignore_errors=True)
    say("  rclone and onedrive-folder installed")
    signed = os.path.exists(H + "/.config/onedrive-folder/rclone.conf")
    if signed:
        subprocess.run([BIN, "stop"], stdin=subprocess.DEVNULL)
    subprocess.run([BIN, "open" if signed else "setup"], stdin=subprocess.DEVNULL)
    if not signed and os.path.exists(H + "/.config/onedrive-folder/rclone.conf"):
        subprocess.run([BIN, "open"], stdin=subprocess.DEVNULL)
    subprocess.run([BIN, "status"], stdin=subprocess.DEVNULL)


def main():
    if os.geteuid() == 0:
        sys.exit("run it as the desktop user, without sudo")
    undo = sys.argv[1:] == ["undo"]
    frame(undo); onedrive(undo); say("DONE")


main()
