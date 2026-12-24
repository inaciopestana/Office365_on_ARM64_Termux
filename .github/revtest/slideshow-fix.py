#!/usr/bin/env python3
"""Trial of the PowerPoint slide show fix: puts four new files in the installed Soda (dxgi.dll for the three architectures and winex11.so).
The original files stay beside them with the ending .r1 and `undo` puts them back. Office must be closed. Nothing else is changed."""
import hashlib, json, os, shutil, subprocess, sys, urllib.request

COMMIT = "2a5d0106649f1bc78a82a8dea66c99f4df2c651f"
FILES = {
    "lib/wine/aarch64-windows/dxgi.dll": "494fd6d115e990abae02eee59ef1dbe509f1e514b46052f4db172e3195b03921",
    "lib/wine/x86_64-windows/dxgi.dll": "053309b217bf1231c33b776337ff8deeb92a5699e1fd04ed67cf20a5c4989b03",
    "lib/wine/i386-windows/dxgi.dll": "c367827fe243b4ace09a684cb8507b615a74e25e3b84a6d94722c454133d25cd",
    "lib/wine/aarch64-unix/winex11.so": "0ddfa5bb5556fb9754e0d86fd1050e039c5c8966f8c8cf55a9638f70fe0840c1",
}
H = os.path.expanduser("~"); D = H + "/.local/share/office365"
sys.path.insert(0, D); sys.dont_write_bytecode = True


def sha(p):
    with open(p, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def main():
    undo = sys.argv[1:] == ["undo"]
    import office365 as o
    o.P, o.R = json.load(open(H + "/.config/office365/config.json"))["prefix"], json.load(open(H + "/.config/office365/config.json"))["runner"]
    R = o.R
    if not R.endswith("e4f733a-aarch64") or not os.path.exists(R + "/bin/wine"):
        sys.exit("STOP: this trial is only for the published Soda; found " + (os.path.basename(R) or "none"))
    if o.is_open():
        sys.exit("STOP: save and close Word, Excel and PowerPoint first, then run this again. Nothing was changed.")
    new = {}
    if not undo:
        for f, s in FILES.items():
            b = urllib.request.urlopen("https://raw.githubusercontent.com/inaciopestana/soda_arm64/%s/new/%s" % (COMMIT, f), timeout=60).read()
            if hashlib.sha256(b).hexdigest() != s:
                sys.exit("STOP: %s arrived incomplete. Nothing was changed; run it again." % f)
            new[f] = b
    print("closing the background part of Office's Wine...")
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
        print("ok " if sha(p) == FILES[f] else "BAD", f)
    print("DONE. " + ("The original files are back." if undo else "Open PowerPoint from the menu and press F5."))


main()
