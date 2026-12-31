#!/bin/bash
# Test only: 7-Zip and PdfCraft as default programs, and the light or dark preference that follows the theme of XFCE
set -u; export DEBIAN_FRONTEND=noninteractive; W=$PWD
apt-get -y -qq install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth x11-xserver-utils x11-utils x11-xkb-utils xkb-data fonts-dejavu-core adwaita-icon-theme gnome-themes-extra xvfb xdotool imagemagick gir1.2-gtk-3.0 python3-gi mesa-vulkan-drivers libgl1-mesa-dri curl >/dev/null 2>&1
S=/usr/local/share/tab-chroot; mkdir -p $S; cp -r config/xfce $S/xfce; cp scripts/chroot/chrome-launch scripts/chroot/tab-theme scripts/chroot/wine-soda scripts/chroot/thunar-hidden/thunar-hidden.so scripts/chroot/thunar-hidden/thunar-hidden.list $S/
T() { TAB_USER=tab ASSUME_YES=1 KB=br "$@" 2>&1 | grep -E "^==>|WARN|ERROR|^E:"; }
apps() { T env APPS=$1 bash scripts/chroot/tab-apps apps; }
echo "@@ the repository of PdfCraft does not answer"; cp /etc/hosts /tmp/hosts; echo "127.0.0.1 getartcraft.com" >> /etc/hosts; apps pdfcraft | cut -c1-150; ls /etc/apt/sources.list.d /etc/apt/keyrings; cat /tmp/hosts > /etc/hosts
echo "@@ both"; apps 7zip,pdfcraft; dpkg-query -W -f='${Package} ${Version}\n' 7zip 7zip-rar pdfcraft; ls /etc/apt/sources.list.d /etc/apt/keyrings; cat /etc/apt/sources.list.d/artcraft.sources
echo "@@ again"; apps 7zip,pdfcraft; apt-get update 2>&1 | grep -iE "^(W|E):|artcraft"
echo "@@ 7z"; cd /tmp; echo oi > a.txt; 7z a t.7z a.txt >/dev/null; rm a.txt; 7z x t.7z >/dev/null; cat a.txt; 7z i | grep -c "Rar"; cd $W
echo "@@ installed by hand before, from the file"; dpkg --purge pdfcraft 2>&1 | tail -2; dpkg -s pdfcraft 2>&1 | head -2; rm /etc/apt/sources.list.d/artcraft.sources /etc/apt/keyrings/artcraft.gpg; curl -fsSL -o /tmp/p.deb https://github.com/storytold/pdfcraft/releases/download/v0.23.2/pdfcraft-0.23.2-linux-aarch64.deb; echo 'APT::Sandbox::User "root";' > /etc/apt/apt.conf.d/01android; ls -l /tmp/p.deb; apt-get -y install /tmp/p.deb 2>&1 | tail -4; ls -la /etc/apt/sources.list.d /etc/apt/keyrings; apps pdfcraft; ls /etc/apt/sources.list.d; apt-get update 2>&1 | grep -iE "^(W|E):|artcraft"; apt-cache policy pdfcraft | sed -n 2,6p
echo "@@ integration"; T bash scripts/chroot/tab-apps xfce-config; T bash scripts/chroot/tab-apps integration; ls -l /usr/local/bin/tab-theme /etc/xdg/autostart/tab-theme.desktop $S/integration*; cat /home/tab/.config/gtk-3.0/settings.ini
# an installation from before: the preference was 1
sed -i 's/prefer-dark-theme=0/prefer-dark-theme=1/' /home/tab/.config/gtk-3.0/settings.ini
python3 - <<'P'
s=open("scripts/ubuntu-chroot.sh").read(); i=s.index('M="$HOME/.config/tab-chroot/theme-decides"'); j=s.index("# keyboard: ABNT2 (br) by default.",i); open("/tmp/start-part.sh","w").write(s[i:j])
P
cat > /tmp/live.py <<'Y'
import gi; gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, GLib
w = Gtk.Window(); w.show_all()
def p():
    ok, c = w.get_style_context().lookup_color("theme_bg_color"); open("/tmp/live.txt", "w").write("%s %.2f" % (Gtk.Settings.get_default().props.gtk_theme_name, (c.red + c.green + c.blue) / 3)); return True
GLib.timeout_add(300, p); Gtk.main()
Y
cat > /tmp/s.sh <<'S'
python3 /tmp/live.py >/dev/null 2>&1 & sleep 2
now() { echo "  $1: program already open: $(cat /tmp/live.txt) (0 black, 1 white); color-scheme $(gsettings get org.gnome.desktop.interface color-scheme); portal says $(gdbus call --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop --method org.freedesktop.portal.Settings.Read org.freedesktop.appearance color-scheme 2>&1 | cut -c1-40); settings.ini $(grep -o 'prefer.*' ~/.config/gtk-3.0/settings.ini); Office would be $(XDG_CURRENT_DESKTOP=XFCE python3 ~/theme.py); tab-theme running: $(pgrep -fc 'bash /usr/local/bin/tab-theme')"; }
th() { xfconf-query -c xsettings -p /Net/ThemeName -s "$1"; sleep 2; }
now "at the start"; import -window root -resize 40% d1.png; th Adwaita; now "Adwaita"; import -window root -resize 40% d2.png; th Adwaita-dark; now "Adwaita-dark"
gsettings set org.gnome.desktop.interface color-scheme default; sleep 1; now "color-scheme changed by hand"
th Adwaita; sed -i 's/theme=0/theme=1/' ~/.config/gtk-3.0/settings.ini; th Adwaita-dark; th Adwaita; now "the preference was turned on by hand, then light again"; th Adwaita-dark
LIBGL_ALWAYS_SOFTWARE=1 pdfcraft > pc.log 2>&1 & sleep 14; xdotool search --onlyvisible --class pdfcraft getwindowname %@ 2>/dev/null | head -2; import -window root -resize 40% d3.png; grep -E "ERROR|panick" pc.log | head -3; xdg-mime query default application/pdf
S
cat > /tmp/u.sh <<'U'
cd ~; export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u) DISPLAY=:9 LANG=en_US.UTF-8 XDG_SESSION_TYPE=x11 GDK_BACKEND=x11 HOME=/home/tab; rm -rf "$XDG_RUNTIME_DIR"; mkdir -p -m 700 "$XDG_RUNTIME_DIR"; (Xvfb :9 -screen 0 1400x900x24 >/dev/null 2>&1 &); sleep 2
bash /tmp/start-part.sh; echo "after start: $(grep -o 'prefer.*' ~/.config/gtk-3.0/settings.ini)"
timeout 240 dbus-run-session -- bash -c "startxfce4 >/dev/null 2>&1 & sleep 14; bash /tmp/s.sh" 2>&1 | grep -vE "dbus-daemon|WARNING|pw.conf|fuse|fallback|control socket|^$" | head -60
U
cp office/launcher/theme.py /home/tab/theme.py; chown tab: /home/tab/theme.py; chmod 755 /tmp/*.sh /tmp/live.py /tmp/start-part.sh; mkdir -p /tmp/.X11-unix /tmp/.ICE-unix; chmod 1777 /tmp/.X11-unix /tmp/.ICE-unix
echo "@@ session"; sudo -u tab -H timeout -k 5 280 bash /tmp/u.sh > /tmp/session.txt 2>&1; cat /tmp/session.txt; pkill -u tab; cd /home/tab; for f in d1 d2 d3; do convert $f.png -quality 70 /tmp/$f.jpg && { echo "@@@ $f"; base64 -w 3000 /tmp/$f.jpg; echo "@@@ end"; }; done; true
