#!/usr/bin/env python3
"""Trial of the smooth letters and shapes (and of the slide show fix): puts twelve new files in the installed Soda, turns on smooth text for the
menus and gives them Segoe UI, from the cloud fonts that Office already downloaded. The original files stay beside the new ones with the ending
.r1, and `undo` puts everything back. Office must be closed. Documents and the rest of the prefix are not touched."""
import glob, hashlib, importlib.util, json, os, shutil, subprocess, sys, tempfile, urllib.request

COMMIT, HERE, NEW = "5094f82edeade682f00bdbd138aaed740af7688e", "f0f1b6924a4b070ba64f452bd0acc466e1d67aa4", "23928ddfb71ddf87e763f0a0fec1809f311ac94859a05605888b0a663a7d28f4"
FILES = {
    "lib/wine/aarch64-windows/dxgi.dll": "076363f327d98da35d35ccdbd9a5d33c59d9b8dff9c8d5c0472f7c9a93c7bae8",
    "lib/wine/x86_64-windows/dxgi.dll": "f2f09fee871719fb2b6bb4c6ee75af5d162e2e121a7b48c20c9abd1fefe9d97f",
    "lib/wine/i386-windows/dxgi.dll": "c39de1082f0c3a676f63fade6244b3086259126f972f17114d31b28b230ca7b0",
    "lib/wine/aarch64-windows/d2d1.dll": "e08228bd2384fe82dd543794cc1883c9e7ef079555fe186c022ec9ddcf354e24",
    "lib/wine/x86_64-windows/d2d1.dll": "ada533f0021eda1ca11e9c2c7642a05dbf74e4d838d4ca69693b1a6d1c2d8531",
    "lib/wine/i386-windows/d2d1.dll": "ed35ebf9672c7a5159fb2c0f73632a10175d022f98598a0356f492a7af7144ae",
    "lib/wine/aarch64-windows/dwrite.dll": "5939b7affaf34cc4f2bf72bae3f6b7fd8f4efe47529610ceb5292992ccd6c439",
    "lib/wine/x86_64-windows/dwrite.dll": "0d818f5bb44239163ce0a71fe753ef0f37cb8734eb7a3a4cbb59d397000fc3bd",
    "lib/wine/i386-windows/dwrite.dll": "8cf3e3dffe2f394045644a50320ea1700212918be9652b4113644b7602e9c7a1",
    "lib/wine/aarch64-unix/winex11.so": "0ddfa5bb5556fb9754e0d86fd1050e039c5c8966f8c8cf55a9638f70fe0840c1",
    "lib/wine/aarch64-unix/win32u.so": "8b72a038abda5c33b10ca0fe360baf6e56823171fba4bb5a9608c197c58448f4",
    "lib/wine/aarch64-unix/dwrite.so": "1b2f31c3ffb5118b7940b3c991bfe50035905c1d8c407f389a9c8bf86050e6fc",
}
H = os.path.expanduser("~"); D = H + "/.local/share/office365"
RAW = "https://raw.githubusercontent.com/inaciopestana/"
KEY = r"HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts"
SMOOTH = (r"HKCU\Software\Wine\Fonts", "SmoothText", "Y")


def get(url, digest):
    b = urllib.request.urlopen(RAW + url, timeout=90).read()
    if hashlib.sha256(b).hexdigest() != digest:
        sys.exit("STOP: a file arrived incomplete. Nothing was changed; run it again.")
    return b


def main():
    undo = sys.argv[1:] == ["undo"]
    c = json.load(open(H + "/.config/office365/config.json"))
    R = c["runner"]
    if not R.endswith("e4f733a-aarch64") or not os.path.exists(R + "/bin/wine"):
        sys.exit("STOP: this trial is only for the published Soda; found " + (os.path.basename(R) or "none"))
    t = tempfile.mkdtemp()
    with open(t + "/office365.py", "wb") as f:
        f.write(get("Office365_on_ARM64_Termux/" + HERE + "/.github/revtest/office365-new.py", NEW))
    spec = importlib.util.spec_from_file_location("office365_new", t + "/office365.py")
    o = importlib.util.module_from_spec(spec); sys.dont_write_bytecode = True; spec.loader.exec_module(o)
    shutil.rmtree(t)
    o.C.update(c); o.P, o.R = c["prefix"], R
    if o.is_open():
        sys.exit("STOP: save and close Word, Excel and PowerPoint first, then run this again. Nothing was changed.")
    new = {} if undo else {f: get("soda_arm64/" + COMMIT + "/new/" + f, s) for f, s in FILES.items()}
    print("closing the background part of Office's Wine...", flush=True)
    subprocess.run([sys.executable, D + "/office365.py", "stop"], stdin=subprocess.DEVNULL)
    for f in FILES:
        p = R + "/" + f
        if undo:
            if os.path.exists(p + ".r1"):
                shutil.copy2(p + ".r1", p + ".new"); os.replace(p + ".new", p)
            print("original back:", f)
            continue
        if not os.path.exists(p + ".r1"):
            shutil.copy2(p, p + ".r1.new"); os.replace(p + ".r1.new", p + ".r1")
        with open(p + ".new", "wb") as g:
            g.write(new[f])
        os.chmod(p + ".new", os.stat(p).st_mode & 0o777); os.replace(p + ".new", p)
        print("ok " if hashlib.sha256(open(p, "rb").read()).hexdigest() == FILES[f] else "BAD", f)
    if undo:
        o.wine("reg", "delete", SMOOTH[0], "/v", SMOOTH[1], "/f")
        for f in glob.glob(c["prefix"] + "/drive_c/[wW]indows/[fF]onts/office365-segoe-ui*.ttf"):
            o.wine("reg", "delete", KEY, "/v", o.font_names(open(f, "rb").read())[2] + " (TrueType)", "/f")
            os.remove(f)
        o.close_wine()
        print("DONE. Everything is as before.")
        return
    fonts = o.interface_font()
    missing = o.register([SMOOTH] + fonts)
    print("smooth menu text:", "BAD" if SMOOTH in missing else "ok")
    have = [n for n in ("Segoe UI", "Segoe UI Bold", "Segoe UI Light", "Segoe UI Semilight", "Segoe UI Semibold") if o.value(KEY, n + " (TrueType)")]
    print("Segoe UI for the menus:", ", ".join(have) or "NOT FOUND among the cloud fonts (the rest works without it)")
    print("DONE. Open Word, Excel or PowerPoint from the menu.")


main()
