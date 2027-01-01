#!/bin/bash
# Test only: the file window of Ubuntu with the published Soda, through the command wine, in an XFCE-like desktop
set -u; export DEBIAN_FRONTEND=noninteractive; sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 >/dev/null
bash office/dependencies.sh pt-BR 2>&1 | tail -1; dpkg-query -W -f='${Package} ${Version} ${db:Status-Status}\n' libgtk-3-0t64 language-pack-gnome-pt; locale -a | grep -i pt | tr '\n' ' '; echo
ldd office/data/file-dialog | grep "not found"; echo "libraries missing: $(ldd office/data/file-dialog | grep -c 'not found')"
apt-get -y -qq install --no-install-recommends xfwm4 xfce4-settings xfconf dbus-x11 xvfb x11-utils x11-xserver-utils xdotool imagemagick gnome-themes-extra adwaita-icon-theme fonts-dejavu-core unzip xz-utils gcc libc6-dev pkg-config libgtk-3-dev libx11-dev >/dev/null 2>&1
(cp -r office/source/file-dialog /tmp/fdsrc; cd /tmp/fdsrc; sh build.sh); sha256sum /tmp/fdsrc/file-dialog office/data/file-dialog | cut -c1-90
install -m 755 scripts/chroot/wine-soda /usr/local/bin/wine; for l in winecfg wineboot wineserver; do ln -sfn wine /usr/local/bin/$l; done; install -m 755 scripts/chroot/onedrive-folder /usr/local/bin/onedrive-folder
cat > /tmp/u.sh <<'U'
cd ~; export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u) DISPLAY=:9 LC_ALL=pt_BR.UTF-8 LANG=pt_BR.UTF-8 LIBGL_ALWAYS_SOFTWARE=1 PATH=/usr/local/bin:/usr/bin:/bin; mkdir -p -m 700 "$XDG_RUNTIME_DIR" t; cd t
curl -fsSL -o soda.zip $(python3 -c "import json;print(json.load(open('$1/office/runner.json'))['url'])"); echo "$(python3 -c "import json;print(json.load(open('$1/office/runner.json'))['sha256'])")  soda.zip" | sha256sum -c; mkdir z; (cd z; unzip -q ../soda.zip); R=$(bash z/*/install.sh | grep -oE '^RESULT: .*' | grep -oE '/[^ ]+' | head -1); echo "runner ${R##*/}, expected $(python3 -c "import json;print(json.load(open('$1/office/runner.json'))['name'])")"; rm soda.zip
mkdir -p ~/.config/office365 ~/of/data; cp -p $1/office/data/file-dialog ~/of/data/; printf "export O365_PREFIX='%s'\nexport O365_RUNNER='%s'\nexport O365_DIR='%s'\n" "$HOME/.wine-office365" "$R" "$HOME/of" > ~/.config/office365/environment.sh
cp $1/.github/revtest/*.exe .; mkdir -p "$HOME/Área de Trabalho" ~/Documents; for i in Um Dois; do echo x > "$HOME/Área de Trabalho/$i.docx"; done
(Xvfb :9 -screen 0 1600x1000x24 >/dev/null 2>&1 &); sleep 2
cat > s.sh <<'S'
xfconf-query -c xsettings -p /Xft/DPI -n -t int -s 144; xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Adwaita-dark; xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3
export FILE_DIALOG_LOG=$HOME/fd.log; A="Z:\\home\\tab\\Área de Trabalho"; wine cmd /c ver | tail -1
g() { n=$1; shift; : > ~/fd.log; (timeout 60 wine "$@" > $n.txt 2>&1 &); for i in $(seq 60); do grep -q drawn ~/fd.log && break; sleep .5; done; sleep 2; }
r() { grep -aE "^(RESULT|Show|show|path|older|ret)|=1 " $1.txt | tr -d '\r' | head -5; awk '/started/{a=$2} /drawn/{printf "  window in %.2f s\n",$2-a}' ~/fd.log; }
echo "@@ save in the desktop folder"; g save fdt.exe save "$A" Novo.docx; import -window root save.png; xdotool key Return; sleep 3; r save
echo "@@ open from it"; g open fdt.exe open "$A"; import -window root open.png; xdotool key Return; sleep 3; r open
echo "@@ as inside Office"; export FILE_WINDOW_BLOCK=1; g block fw9.exe; xdotool key Return; sleep 3; r block; unset FILE_WINDOW_BLOCK
echo "@@ older program"; g old ofn.exe save "$A" Velho; xdotool key Return; sleep 3; r old
echo "@@ for one program: Wine's"; : > ~/fd.log; (WINE_FILE_DIALOG= timeout 20 wine fdt.exe save "$A" Novo.docx > w.txt 2>&1 &); sleep 9; import -window root wine.png; wc -l < ~/fd.log; wineserver -k
echo "@@ for all: Wine's"; touch ~/.config/office365/file-window-wine; : > ~/fd.log; (timeout 20 wine fdt.exe save "$A" Novo.docx > w.txt 2>&1 &); sleep 9; wc -l < ~/fd.log; wineserver -k
S
dbus-run-session -- bash s.sh 2>&1 | grep -vE "Gtk-WARNING|dbus-daemon|WARNING|^$" | grep -vE 'server-side|machine-id' | head -80
for f in save open wine; do convert $f.png -resize 50% -quality 60 $f.jpg; echo "@@@ $f"; base64 -w 3000 $f.jpg; echo "@@@ end"; done
U
chmod 755 /tmp/u.sh; mkdir -p /tmp/.X11-unix; chmod 1777 /tmp/.X11-unix; chmod -R a+rX .; sudo -u tab -H bash /tmp/u.sh $PWD
