#!/bin/bash
# Test only: what 7zip-rar and PdfCraft need, and what a change of theme does in XFCE
set -u; export DEBIAN_FRONTEND=noninteractive
echo "@@ sources"; cat /etc/apt/sources.list.d/*.sources | grep -v '^#'; apt-cache policy 7zip 7zip-rar | sed -n 1,20p
apt-get install -y -qq --no-install-recommends 7zip 7zip-rar >/dev/null 2>&1; dpkg -l 7zip 7zip-rar | tail -2; dpkg -L 7zip 7zip-rar | grep -E "bin/|\.so"; 7z i 2>/dev/null | grep -i rar | head
echo "@@ pdfcraft"; install -d /etc/apt/keyrings
sed -n '/^-----BEGIN/,/^-----END/p' .github/revtest/artcraft-key.asc | sed -e '1,/^$/d' -e '/^=/d' -e '/^-----/d' | base64 -d > /etc/apt/keyrings/artcraft.gpg
apt-get install -y -qq gnupg curl >/dev/null 2>&1; gpg --show-keys --with-colons /etc/apt/keyrings/artcraft.gpg 2>/dev/null | grep -E "^(pub|fpr|sub)"
printf 'Types: deb\nURIs: https://getartcraft.com/apt\nSuites: stable\nComponents: main\nArchitectures: arm64\nSigned-By: /etc/apt/keyrings/artcraft.gpg\n' > /etc/apt/sources.list.d/artcraft.sources
apt-get update 2>&1 | grep -iE "artcraft|err|warn"; cat /var/lib/apt/lists/*artcraft*Packages 2>/dev/null | grep -E "^(Package|Version|Architecture|Size|Depends|Installed-Size)" | tail -24; apt-cache policy pdfcraft | head -8
apt-get install -y --no-install-recommends pdfcraft 2>&1 | tail -4; dpkg -L pdfcraft | grep -vE "/doc/|locale|icons" | head -40; cat /usr/share/applications/*pdfcraft*.desktop; ls -la /etc/apt/sources.list.d; cat /etc/apt/sources.list.d/artcraft*
echo "@@ themes"; apt-get install -y -qq --no-install-recommends xvfb dbus-x11 xfce4-settings xfwm4 xfconf xfce4-panel thunar gnome-themes-extra gir1.2-gtk-3.0 python3-gi dconf-gsettings-backend gsettings-desktop-schemas libglib2.0-bin x11-utils imagemagick xdotool fonts-dejavu-core mesa-vulkan-drivers libgl1-mesa-dri >/dev/null 2>&1; dpkg-query -W xfce4-settings libgtk-3-0t64 libgtk-4-1 2>/dev/null
cat > /tmp/live.py <<'Y'
import gi, sys; gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, GLib
w = Gtk.Window(); w.show_all()
def p():
    ok, c = w.get_style_context().lookup_color("theme_bg_color"); ok2, b = w.get_style_context().lookup_color("theme_selected_bg_color"); s = Gtk.Settings.get_default()
    print("   running app: %-13s prefers=%d background %.2f selected %.2f" % (s.props.gtk_theme_name, s.props.gtk_application_prefer_dark_theme, (c.red + c.green + c.blue) / 3, (b.red + b.green + b.blue) / 3), flush=True); return True
GLib.timeout_add(1000, p); Gtk.main()
Y
cat > /tmp/s.sh <<'S'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 2; mkdir -p ~/.config/gtk-3.0
g() { echo "   gsettings: theme $(gsettings get org.gnome.desktop.interface gtk-theme), scheme $(gsettings get org.gnome.desktop.interface color-scheme)"; }
gsettings set org.gnome.desktop.interface color-scheme prefer-dark
for pref in 1 0; do echo "  prefers=$pref when the program opened"; printf '[Settings]\ngtk-theme-name=Adwaita-dark\ngtk-application-prefer-dark-theme=%s\n' $pref > ~/.config/gtk-3.0/settings.ini
xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Adwaita-dark; sleep 1; python3 /tmp/live.py 2>/dev/null & p=$!; sleep 2.5; g; xfconf-query -c xsettings -p /Net/ThemeName -s Adwaita; sleep 2; g; xfconf-query -c xsettings -p /Net/ThemeName -s Adwaita-dark; sleep 2; kill $p; done
echo "@@ pdfcraft opens"; (LIBGL_ALWAYS_SOFTWARE=1 timeout 25 pdfcraft > pc.log 2>&1 &); sleep 15; xdotool search --name "" getwindowname %@ 2>/dev/null | sort | uniq -c | head; tail -5 pc.log
S
mkdir -p /home/tab; chmod 755 /tmp/s.sh /tmp/live.py; su tab -c 'cd ~; Xvfb :9 -screen 0 1280x800x24 >/dev/null 2>&1 & sleep 1; DISPLAY=:9 XDG_CURRENT_DESKTOP=XFCE dbus-run-session -- bash /tmp/s.sh' 2>&1 | grep -v dbus-daemon
