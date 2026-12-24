# as root, in a clean Ubuntu 26.04 ARM64: the look, the Office menu and real windows of the published Soda in the taskbar
set -u; export DEBIAN_FRONTEND=noninteractive; W=$PWD
apt-get install -y -qq --no-install-recommends xfce4-panel xfce4-settings xfwm4 xfconf exo-utils thunar librsvg2-common dbus-x11 xvfb xauth x11-utils xdotool imagemagick fonts-dejavu-core adwaita-icon-theme bubblewrap at-spi2-core xfdesktop4 python3-gi gir1.2-secret-1 xdg-utils desktop-file-utils >/dev/null
mkdir -p /usr/local/share/tab-chroot; cp -r config/xfce /usr/local/share/tab-chroot/xfce
TAB_USER=tab ASSUME_YES=1 APPS=xclip bash scripts/chroot/tab-apps apps 2>&1 | tail -4; command -v xclip
TAB_USER=tab ASSUME_YES=1 bash scripts/chroot/tab-apps xfce-config 2>&1 | tail -3
echo "@@ thunar launcher"; ls -l /home/tab/.local/share/applications; grep -n "^Icon\|^Exec\|^\[" /home/tab/.local/share/applications/thunar.desktop; diff /usr/share/applications/thunar.desktop /home/tab/.local/share/applications/thunar.desktop; dpkg -L papirus-icon-theme | grep "/user-blue-home" | head -3
sysctl -w kernel.apparmor_restrict_unprivileged_userns=0; sudo -u tab bwrap --unshare-all --ro-bind / / true && echo "bwrap ok"
bash office/first-run.sh prepare tab pt-BR word,excel,powerpoint; rm -f /home/tab/.config/autostart/office365-setup.desktop; ls -ld /home/tab/.local /home/tab/.local/share /home/tab/.local/share/applications
cp -r office /home/tab/office; chown -R tab: /home/tab/office
cat > /tmp/u.sh <<'U'
cd ~; mkdir -p run; chmod 700 run; export XDG_RUNTIME_DIR=$HOME/run DISPLAY=:9 LANG=C.UTF-8 XDG_CURRENT_DESKTOP=XFCE
curl -fsSL -o soda.zip https://github.com/inaciopestana/soda_arm64/releases/download/soda-office365-r1/soda-office365-arm64.zip; mkdir z; (cd z; unzip -q ../soda.zip); R=$(bash z/*/install.sh | grep -oE '^RESULTADO: .*' | grep -oE '/[^ ]+' | head -1); echo "runner $R"
O="$HOME/.wine-office365/drive_c/Program Files/Microsoft Office/root/Office16"; mkdir -p "$O"; for a in WINWORD EXCEL POWERPNT; do : > "$O/$a.EXE"; done
(Xvfb :9 -screen 0 1600x900x24 >/dev/null 2>&1 &); sleep 2
cat > s.sh <<'S'
xfsettingsd & xfwm4 & sleep 3; xfce4-panel > panel.log 2>&1 & sleep 6
echo "@@ menu"; python3 - <<'P'
import sys; sys.path.insert(0,"/home/tab/office"); sys.dont_write_bytecode=True
import office365 as o
o.load(); o.menu(); print(open("/home/tab/.local/share/desktop-directories/office365.directory").read()); print(open("/home/tab/.local/share/applications/office365-word.desktop").read()); print(open("/home/tab/.local/share/applications/office365-open-word.desktop").read())
P
export FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu WINEDEBUG=-all WINEDLLOVERRIDES="winemenubuilder=d;mscoree=d;mshtml=d" WINEPREFIX=$HOME/p1
$R/bin/wine wineboot -u >/dev/null 2>&1; $R/bin/wineserver -w
i=0; for APP in WINWORD EXCEL POWERPNT none; do
  if [ $APP = none ]; then unset SteamAppId; else export SteamAppId="office365-${APP,,}"; fi
  $R/bin/wine notepad & sleep 7; w=$(xdotool search --onlyvisible --name "Notepad" | tail -1); echo "$APP: $(xprop -id $w WM_CLASS)"; xdotool windowsize $w 300 200 windowmove $w $((i*320+20)) 60; i=$((i+1)); done
sleep 3; import -window root all.png; convert all.png -gravity south -crop 1600x70+0+0 +repage -crop 700x70+0+0 +repage bar.png
xfce4-popup-applicationsmenu & sleep 4; import -window root menu.png; convert menu.png -gravity southwest -crop 700x620+0+0 +repage menu2.png
xdotool key Escape; sleep 1; thunar "$HOME" & sleep 6; import -window root th.png; convert th.png -resize 60% th2.png
$R/bin/wineserver -k; pkill -x xfce4-panel; tail -5 panel.log
S
export R; dbus-run-session -- bash s.sh 2>&1 | grep -v "Gtk-WARNING\|Gdk-\|dconf\|^$" | head -120
for f in bar menu2 th2; do echo "@@@ $f"; base64 -w 3000 $f.png; echo "@@@ end"; done
U
chmod 755 /tmp/u.sh
# bookmarks, with the function taken from the script itself
mkdir -p /mnt/sdcard /mnt/ext; ln -s /mnt/sdcard /home/tab/sdcard; ln -s /mnt/ext /home/tab/ext
python3 - <<'P'
s=open("scripts/ubuntu-chroot.sh").read(); a=s.index("bookmarks() {"); b=s.index("\nbookmarks\n",a); open("/tmp/bm.sh","w").write(s[a:b]+"\nbookmarks\n")
P
mount -t tmpfs t /mnt/sdcard && mkdir -p /mnt/ext/1A2B-3C4D && mount -t tmpfs t /mnt/ext/1A2B-3C4D && echo mounted; sudo -u tab -H bash /tmp/bm.sh; echo "@@ bookmarks"; cat /home/tab/.config/gtk-3.0/bookmarks
sudo -u tab -H bash /tmp/u.sh
