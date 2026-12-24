#!/usr/bin/env python3
"""Trial of OneDrive as a folder in Thunar, on demand, for the Ubuntu of Office365_on_ARM64_Termux. Run it in a terminal of the desktop. It installs rclone and
the program onedrive-folder; then Chrome opens and you sign in to your account there. `undo` turns the folder off. Nothing is deleted in the cloud."""
import hashlib, os, shutil, subprocess, sys, tempfile, urllib.request

HERE = "ff1d9d9e4ce7ef66d547e220dc33f5d95ccb0ba3"
RAW = "https://raw.githubusercontent.com/inaciopestana/"
FILES = {"onedrive-folder": "4eb2362b2cab655849a783c26646ee76fbd28304e611231b4cecd0ded6a1fa49", "open-file.sh": "3ad131aad02cbbee3a18eccf95816db60be63981ab9236a3aa538d2154c82b75"}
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


def sudo(*a):
    r = subprocess.run(["sudo", *a], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.returncode:
        sys.exit("STOP: sudo %s\n%s" % (" ".join(a)[:80], r.stdout[-600:]))


def onedrive(undo):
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
    onedrive(undo); say("DONE")


main()
