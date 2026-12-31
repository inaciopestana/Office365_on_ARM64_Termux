#!/bin/bash
# Test only: which drawing of Papirus is used for each size
export DEBIAN_FRONTEND=noninteractive; apt-get -y -qq install --no-install-recommends papirus-icon-theme xvfb python3-gi gir1.2-gtk-3.0 inkscape adwaita-icon-theme >/dev/null 2>&1; dpkg-query -W papirus-icon-theme; cd /usr/share/icons/Papirus
echo "@@ declared"; awk -F= '/^\[/{n=$0} /symbolic/&&/^\[/{p=1} /^\[/&&!/symbolic/{p=0} p&&/^(Size|Type|MinSize|MaxSize|Scale|Threshold)=/{a[n]=a[n]" "$0} END{for(k in a) print k a[k]}' index.theme | sort | grep -E "actions|\[symbolic" | head -30; grep -n "^Inherits" index.theme; ls -d */symbolic symbolic 2>/dev/null | tr '\n' ' '; for s in 16x16 22x22 24x24 32x32; do ls -l $s/symbolic/actions 2>/dev/null | sed -n 2,3p; done; head -c 600 24x24/symbolic/actions/edit-copy-symbolic.svg; echo; head -c 400 16x16/symbolic/actions/edit-copy-symbolic.svg; echo
cat > /tmp/l.py <<'Y'
import gi, sys; gi.require_version("Gtk", "3.0"); from gi.repository import Gtk, Gio
t = Gtk.IconTheme.new(); t.set_custom_theme("Papirus"); t.append_search_path("/usr/share/inkscape/icons")
for p in sys.argv[1:]: t.prepend_search_path(p)
for n in ("edit-copy-symbolic", "document-new-symbolic", "tool-spray-symbolic", "zoom-page-symbolic", "go-up-symbolic", "draw-cuboid-symbolic"):
    print(n, " ".join("%d:%s" % (s, "/".join(t.lookup_icon(n, s, Gtk.IconLookupFlags.FORCE_SIZE).get_filename().split("/")[-5:-1]) if t.lookup_icon(n, s, 0) else "-") for s in (16, 20, 21, 24, 28, 32)))
Y
echo "@@ chosen"; xvfb-run -a python3 /tmp/l.py; echo "@@ without the drawings with margins"; mkdir -p /tmp/ov/Papirus; python3 - <<'Y'
import re
s = open("/usr/share/icons/Papirus/index.theme").read()
print([d for d in re.search(r"(?m)^Directories=(.*)$", s).group(1).split(",") if "symbolic" in d and "@" not in d][:20])
s = re.sub(r"(?m)^(Directories|ScaledDirectories)=(.*)$", lambda m: m.group(1) + "=" + ",".join(d for d in m.group(2).split(",") if not re.match(r"(22x22|24x24)(@2x)?/symbolic", d)), s)
open("/tmp/ov/Papirus/index.theme", "w").write(s)
Y
xvfb-run -a python3 /tmp/l.py /tmp/ov
