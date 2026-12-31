#!/bin/bash
# Test only: an installation with the sixth published Soda is updated to the seventh one, goes back and returns; then the same with the third one present
set -u; export DEBIAN_FRONTEND=noninteractive
bash office/dependencies.sh pt-BR >/dev/null 2>&1; apt-get install -y -qq --no-install-recommends xfce4-settings xfwm4 xfconf zenity xdotool imagemagick greybird-gtk-theme arc-theme gnome-themes-extra gir1.2-gtk-3.0 dconf-gsettings-backend gsettings-desktop-schemas xvfb dbus-x11 xz-utils shared-mime-info papirus-icon-theme gnome-keyring procps desktop-file-utils >/dev/null 2>&1
mkdir -p /tmp/fo; tar -C /tmp/fo -xJf .github/revtest/fake-office.tar.xz; cp .github/revtest/focus.exe .github/revtest/an.exe .github/revtest/cfs.exe .github/revtest/colors.ttf .github/revtest/fakeapp.exe /tmp/fo/; cp -r office /home/tab/office; chmod -R a+rX /tmp/fo; chown -R tab: /home/tab
cp scripts/chroot/chrome-launch /home/tab/chrome-launch; chown tab: /home/tab/chrome-launch
cat > /tmp/u.sh <<'U'
cd ~; export XDG_CURRENT_DESKTOP=XFCE DISPLAY=:9 XDG_RUNTIME_DIR=$HOME/run LANG=C.UTF-8; mkdir -p -m 700 run
(Xvfb :9 -screen 0 1280x800x24 >/dev/null 2>&1 &); sleep 2
curl -fsSL -o r1.zip https://github.com/inaciopestana/soda_arm64/releases/download/soda-office365-r8/soda-office365-arm64.zip; mkdir z; (cd z; unzip -q ../r1.zip); R=$(bash z/*/install.sh | grep -oE '^RESULT(ADO)?: .*' | grep -oE '/[^ ]+' | head -1); echo "old runner: $R"
export FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu WINEDEBUG=-all WINEPREFIX=$HOME/.wine-office365
WINEDLLOVERRIDES="winemenubuilder=d;mscoree=d;mshtml=d" $R/bin/wine wineboot -u >/dev/null 2>&1; $R/bin/wineserver -w; cp -r /tmp/fo/drive_c/. "$WINEPREFIX/drive_c/"
python3 - <<'P'
import re
t=open("/tmp/fo/system.reg").read(); s=open("/home/tab/.wine-office365/system.reg",encoding="utf-8",errors="surrogateescape").read()
open("/home/tab/.wine-office365/system.reg","w",encoding="utf-8",errors="surrogateescape").write(s.rstrip("\n")+"\n\n"+t[t.index("["):])
P
mkdir -p .config/office365; printf '{"prefix": "%s", "runner": "%s", "language": "pt-BR", "dpi": 144, "apps": ["word","excel","powerpoint"], "composition": "2108", "fonts": "none"}' "$WINEPREFIX" "$R" > .config/office365/config.json
cp /tmp/fo/focus.exe /tmp/fo/an.exe /tmp/fo/cfs.exe /tmp/fo/colors.ttf .
W() { WINEDEBUG=-all WINEPREFIX=$HOME/.wine-office365 FEX_APP_CONFIG=$r/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$r/share/fex-emu timeout 90 "$r/bin/wine" "$@" 2>/dev/null | tr -d '\r'; }
AN() { r="$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])')"; echo "  answers with $(basename "$r"): $(W ./an.exe | head -1) / $(W ./cfs.exe colors.ttf) / focus event: $(W ./focus.exe 0 | tail -1)"; WINEPREFIX=$HOME/.wine-office365 "$r/bin/wineserver" -k; WINEPREFIX=$HOME/.wine-office365 "$r/bin/wineserver" -w; }
unset FEX_APP_CONFIG FEX_APP_CONFIG_LOCATION WINEDEBUG WINEPREFIX
echo "@@ adjust"; python3 office/office365.py adjust --no-account --fonts none 2>&1 | tail -60
echo "@@ again"; python3 office/office365.py adjust --no-account --fonts none 2>&1 | grep -i "soda\|runner\|STOP\|Error\|icons\|appear"
O=.local/bin/office365
N() { python3 -c 'import json,os;print("  config:",os.path.basename(json.load(open("/home/tab/.config/office365/config.json"))["runner"]))'; grep -o "soda-[^']*" .config/office365/environment.sh; ls .local/share/office365/runners .local/share/bottles/runners 2>/dev/null; }
N; P=$HOME/.wine-office365; L=~/.local/share/office365/launcher; for a in WINWORD EXCEL; do cp ~/fakeapp.exe "$P/drive_c/Program Files/Microsoft Office/root/Office16/$a.EXE"; done
cat > th.sh <<'S'
P=$HOME/.wine-office365; L=~/.local/share/office365/launcher; O=.local/bin/office365
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3
mkdir -p .config/gtk-3.0; printf '[Settings]\ngtk-theme-name=Adwaita-dark\ngtk-application-prefer-dark-theme=%s\n' 1 > .config/gtk-3.0/settings.ini
cat > seen.py <<'Y'
import gi; gi.require_version("Gtk", "3.0")
from gi.repository import Gtk
w = Gtk.Window(); w.show_all(); ok, c = w.get_style_context().lookup_color("theme_bg_color"); print("%.2f" % ((c.red + c.green + c.blue) / 3) if ok else "?")
Y
seen() { python3 seen.py 2>/dev/null; }
for t in Adwaita-dark:1 Adwaita:1 Adwaita:0 Greybird:0 Greybird-dark:0 Arc:0 Arc-Dark:0 Arc-Darker:0; do
  sed -i "s/^gtk-application.*/gtk-application-prefer-dark-theme=${t#*:}/" .config/gtk-3.0/settings.ini; xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s "${t%:*}"; sleep 1.5
  echo "  $t: theme.py says $(python3 $L/theme.py); a GTK 3 window is $(seen) (0 black, 1 white)"
done
go() { rm -f "$P/drive_c/theme.log"; timeout 60 bash $L/begin.sh "$1" > go.log 2>&1 & for i in $(seq 50); do sleep 1; [ -s "$P/drive_c/theme.log" ] && break; done; echo "  $2: $(tr -d '\r' < "$P/drive_c/theme.log")"; }
th() { sed -i "s/^gtk-application.*/gtk-application-prefer-dark-theme=0/" .config/gtk-3.0/settings.ini; xfconf-query -c xsettings -p /Net/ThemeName -s "$1"; }
th Adwaita-dark; go WINWORD "dark desktop, Word"; go EXCEL "same, Excel beside it"
th Greybird; sleep 1; go EXCEL "now light, Excel with Word open"; $O stop | tail -1; go WINWORD "light, Word opened again"; $O stop | tail -1
grep -a -A4 'Themes\\\\Personalize\]' $P/user.reg
S
dbus-run-session -- bash th.sh 2>&1 | grep -v "Gtk-\|dconf\|^$\|WARNING"
U
chmod 755 /tmp/u.sh; sudo -u tab -H bash /tmp/u.sh
