#!/usr/bin/env python3
"""Tells the Windows of Office whether the desktop is dark. Office follows it when its own theme is "Use system setting".

theme.py                   prints dark, light, or nothing if it cannot be known
theme.py USER.REG          with Wine stopped: writes it in the file
theme.py USER.REG running  with Wine running: prints a .reg file, only if the answer changed
"""
import glob, os, re, subprocess, sys, time
H = os.path.expanduser("~")
CONF = os.environ.get("XDG_CONFIG_HOME") or H + "/.config"
KEY = r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
NAMES = ("AppsUseLightTheme", "SystemUsesLightTheme")


def ask(*command):
    try:
        r = subprocess.run(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=3)
        return r.stdout.strip().strip("'") if r.returncode == 0 else ""
    except (OSError, subprocess.SubprocessError):
        return ""


def read(f):
    try:
        with open(f, encoding="utf-8", errors="replace") as h:
            return h.read()
    except OSError:
        return ""


def background(css):
    """How light the background of a GTK theme is, from 0 to 1, if its file says so"""
    for name in ("theme_bg_color", "bg_color", "theme_base_color"):
        m = re.search(r"@define-color\s+%s\s+(?:#([0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b|rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\))" % name, css)
        if m:
            h = m[1] and (m[1] if len(m[1]) == 6 else "".join(c * 2 for c in m[1]))
            r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4)) if h else (int(x) for x in m.group(2, 3, 4))
            return (0.299 * r + 0.587 * g + 0.114 * b) / 255
    return None


def dark():
    """True, False, or None if it cannot be known"""
    xfce = "xfce" in os.environ.get("XDG_CURRENT_DESKTOP", "").lower() or bool(ask("pgrep", "-u", str(os.getuid()), "-x", "xfce4-session"))
    theme = ""
    if xfce:        # what you choose in Settings > Appearance
        m = re.search(r'name="ThemeName"[^>]* value="([^"]+)"', read(CONF + "/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"))
        theme = ask("xfconf-query", "-c", "xsettings", "-p", "/Net/ThemeName") or (m[1] if m else "")
    else:
        scheme = ask("gsettings", "get", "org.gnome.desktop.interface", "color-scheme")
        if scheme in ("prefer-dark", "prefer-light"):
            return scheme == "prefer-dark"
    theme = theme or ask("gsettings", "get", "org.gnome.desktop.interface", "gtk-theme")
    if not theme or "/" in theme:
        return None
    # themes with two versions show the dark one when this is on, and "start" turns it on
    prefers = bool(re.search(r"(?mi)^\s*gtk-application-prefer-dark-theme\s*=\s*(1|true)\s*$", read(CONF + "/gtk-3.0/settings.ini")))
    folders = [d + "/" + theme + "/gtk-3.0" for d in (H + "/.themes", H + "/.local/share/themes", "/usr/local/share/themes", "/usr/share/themes")]
    folder = next((d for d in folders if os.path.exists(d + "/gtk.css")), "")
    two = theme in ("Adwaita", "Default") or bool(folder) and os.path.exists(folder + "/gtk-dark.css")
    if folder:
        files = [folder + "/gtk-dark.css"] if prefers and two else [folder + "/gtk.css"] + sorted(set(glob.glob(folder + "/*.css")) - {folder + "/gtk.css", folder + "/gtk-dark.css"})
        light = next((x for x in map(background, map(read, files)) if x is not None), None)
        if light is not None:
            return light < 0.5
    return bool(re.search(r"dark(?!er)|black|night|noir", theme, re.I)) or prefers and two       # "Darker" ones are light, with a dark title bar


def main():
    d = dark()
    if len(sys.argv) < 2:
        print("" if d is None else "dark" if d else "light")
        return
    if d is None:
        return
    f = sys.argv[1]
    with open(f, encoding="utf-8", errors="surrogateescape", newline="") as h:
        t = h.read()
    if not t.startswith("WINE REGISTRY"):
        return
    n = "\r\n" if "\r\n" in t[:200] else "\n"
    lines = ['"%s"=dword:%08x' % (x, not d) for x in NAMES]
    m = re.search(r"(?mi)^\[%s\][^\n]*\n(?:(?!\[).*\n?)*" % re.escape(KEY.replace("\\", "\\\\")), t)
    if m and all(x in m[0].splitlines() for x in lines):
        return
    if len(sys.argv) > 2:
        print("Windows Registry Editor Version 5.00\r\n\r\n[HKEY_CURRENT_USER\\%s]\r\n%s\r" % (KEY, "\r\n".join(lines)))
        return
    if m:
        rest = [l for l in m[0].splitlines() if not l.lower().startswith(tuple('"%s"=' % x.lower() for x in NAMES))]
        while rest and not rest[-1].strip():
            rest.pop()
        new = t[:m.start()] + n.join(rest + lines) + n + n + t[m.end():]
    else:
        new = t.rstrip("\r\n") + n + n + "[%s] %d" % (KEY.replace("\\", "\\\\"), time.time()) + n + n.join(lines) + n
    with open(f + ".tmp-office365", "w", encoding="utf-8", errors="surrogateescape", newline="") as h:
        h.write(new)
    os.replace(f + ".tmp-office365", f)


main()
