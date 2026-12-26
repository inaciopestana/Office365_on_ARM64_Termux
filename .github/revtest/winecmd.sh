#!/bin/bash
# Test only: the wine command with the published Soda
set -u; export DEBIAN_FRONTEND=noninteractive; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null
apt-get -y -qq install --no-install-recommends xfwm4 xfce4-settings xfconf dbus-x11 xvfb x11-utils x11-xserver-utils xdotool imagemagick gnome-themes-extra adwaita-icon-theme fonts-dejavu-core unzip xz-utils xxd >/dev/null 2>&1
bash office/dependencies.sh pt-BR 2>&1 | tail -1
install -m 755 scripts/chroot/wine-soda /usr/local/bin/wine; for l in winecfg wineboot wineserver; do ln -sfn wine /usr/local/bin/$l; done
cat > /tmp/u.sh <<'U'
cd ~; export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u) DISPLAY=:9 LANG=en_US.UTF-8 LIBGL_ALWAYS_SOFTWARE=1 PATH=/usr/local/bin:/usr/bin:/bin; mkdir -p -m 700 "$XDG_RUNTIME_DIR" t; cd t
echo "-- before Soda is installed: $(wine winecfg 2>&1)"
curl -fsSL -o soda.zip $(python3 -c "import json;print(json.load(open('$1/office/runner.json'))['url'])"); mkdir z; (cd z; unzip -q ../soda.zip); R=$(bash z/*/install.sh | grep -oE '^RESULT: .*' | grep -oE '/[^ ]+' | head -1); echo "runner ${R##*/}"; rm soda.zip
mkdir -p ~/.config/office365 ~/.cache/wine; printf "export O365_PREFIX='%s'\nexport O365_RUNNER='%s'\n" "$HOME/.wine-office365" "$R" > ~/.config/office365/environment.sh
curl -fsSL -o ~/.cache/wine/wine-gecko-2.47.4-x86_64.msi https://dl.winehq.org/wine/wine-gecko/2.47.4/wine-gecko-2.47.4-x86_64.msi
(Xvfb :9 -screen 0 1600x1000x24 >/dev/null 2>&1 &); sleep 2
cat > s.sh <<'S'
export FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu
xfconf-query -c xsettings -p /Xft/DPI -n -t int -s 144; xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Adwaita-dark; xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3
shot() { sleep ${2:-4}; import -window root $1.png; }
el() { echo "$(( ($(date +%s%N) - $1) / 1000000 )) ms"; }
echo "@@ first use"; t=$(date +%s%N); wine cmd /c ver 2>&1 | tail -3; echo "first: $(el $t)"; t=$(date +%s%N); wine cmd /c ver | tail -1; echo "second: $(el $t)"; ls -A ~/.wine; cat ~/.wine/.tab-chroot-look
echo "-- settings"; for k in 'Control Panel\\Desktop' 'Themes\\Personalize' 'ThemeManager' 'Control Panel\\Colors'; do wineserver -w; done; grep -A3 -F -e '[Control Panel\\Desktop]' -e 'Themes\\Personalize]' -e 'ThemeManager]' ~/.wine/user.reg | grep -E '^\[|LogPixels|Light|Active|#time' | grep -v time; grep -a LogPixels ~/.wine/user.reg; grep -c '"WindowText"="238 238 236"' ~/.wine/user.reg; grep -A3 'Wine\\\\Mono\|Wine\\\\MSHTML' ~/.wine/system.reg | grep -E "^\[|Path" | head -5
echo "-- menus and associations made"; ls ~/.local/share/applications ~/.local/share/mime/packages 2>/dev/null | head; ls -R ~/.local/share/applications/wine 2>/dev/null | head
echo "@@ windows"; winecfg & shot winecfg 12; xdotool search --name "Wine configuration" | tail -1 | xargs -I{} xdotool getwindowgeometry {} | tail -1; xdotool search --name "Wine configuration" windowclose; wineserver -k; sleep 2
printf 'Texto de teste\r\nsegunda linha\r\n' > nota.txt; xxd nota.txt | head -2; wine notepad nota.txt & sleep 9; w=$(xdotool search --name Notepad | tail -1); xdotool windowactivate $w; xdotool type "digitado aqui"; shot notepad 3; wineserver -k; sleep 2
wine notepad "Z:\\home\\tab\\t\\nota.txt" & shot notepadz 9; wineserver -k; sleep 2; wine reg add 'HKCU\Software\Wine\Fonts' /v SmoothText /d N /f >/dev/null; wine notepad nota.txt & shot notepadsm 9; wineserver -k; sleep 2; wine write & shot write 9; wineserver -k; sleep 2
WINE_LOOK=light wine; wine notepad nota.txt & shot notepadlight 9; wineserver -k; sleep 2; WINE_LOOK=dark wine
WINEPREFIX=~/raw WINEDLLOVERRIDES="mscoree,mshtml=" $R/bin/wine wineboot -i >/dev/null 2>&1; WINEDEBUG=-all WINEPREFIX=~/raw $R/bin/wine notepad nota.txt & shot notepadraw 9; WINEPREFIX=~/raw $R/bin/wineserver -k; sleep 1
echo "@@ what the person changes stays"; wine reg add 'HKCU\Control Panel\Desktop' /v LogPixels /t REG_DWORD /d 120 /f >/dev/null; wine cmd /c ver >/dev/null; wine reg query 'HKCU\Control Panel\Desktop' /v LogPixels | grep Log
echo "@@ light"; WINE_LOOK=light wine; winecfg & shot light 9; wineserver -k; sleep 2; WINE_LOOK=blue wine; echo "exit $?"
echo "@@ a folder that already existed, made by the runner itself"; WINEPREFIX=~/outro WINEDLLOVERRIDES="mscoree,mshtml=" $R/bin/wine wineboot -i >/dev/null 2>&1; WINEPREFIX=~/outro $R/bin/wineserver -w; WINEPREFIX=~/outro winecfg & shot outro 12; WINEPREFIX=~/outro wineserver -k; ls -d ~/outro/.tab*
echo "@@ Office's folder"; WINEPREFIX=~/.wine-office365 wine winecfg; echo "exit $?"; WINEPREFIX=~/../tab/.wine-office365/ wineserver -k; echo "exit $?"; ls -d ~/.wine-office365 2>&1
echo "@@ without DPI in the desktop"; grep -c . /dev/null; xrdb -query | grep dpi; wine --version; wineserver --version
S
export R; dbus-run-session -- bash s.sh 2>&1 | grep -vE "Gtk-WARNING|dbus-daemon|WARNING|^$" | grep -vE 'server-side|machine-id' | head -120
for f in *.png; do convert $f -resize 55% -quality 70 ${f%.png}.jpg; echo "@@@ ${f%.png}"; base64 -w 3000 ${f%.png}.jpg; echo "@@@ end"; done
U
chmod 755 /tmp/u.sh; mkdir -p /tmp/.X11-unix; chmod 1777 /tmp/.X11-unix; chmod -R a+rX .; sudo -u tab -H bash /tmp/u.sh $PWD
