#!/bin/bash
# Test only: an installation with the sixth published Soda is updated to the seventh one, goes back and returns; then the same with the third one present
set -u; export DEBIAN_FRONTEND=noninteractive
bash office/dependencies.sh pt-BR >/dev/null 2>&1; apt-get install -y -qq --no-install-recommends xvfb xfwm4 dbus-x11 xz-utils shared-mime-info papirus-icon-theme gnome-keyring procps desktop-file-utils >/dev/null 2>&1
mkdir -p /tmp/fo; tar -C /tmp/fo -xJf .github/revtest/fake-office.tar.xz; cp .github/revtest/focus.exe .github/revtest/an.exe .github/revtest/cfs.exe .github/revtest/colors.ttf .github/revtest/palette.exe .github/revtest/first.exe /tmp/fo/; cp -r office /home/tab/office; chmod -R a+rX /tmp/fo; chown -R tab: /home/tab
cp scripts/chroot/chrome-launch /home/tab/chrome-launch; chown tab: /home/tab/chrome-launch
cat > /tmp/u.sh <<'U'
cd ~; export XDG_CURRENT_DESKTOP=XFCE DISPLAY=:9 XDG_RUNTIME_DIR=$HOME/run LANG=C.UTF-8; mkdir -p -m 700 run
(Xvfb :9 -screen 0 1280x800x24 >/dev/null 2>&1 &); sleep 2
curl -fsSL -o r1.zip https://github.com/inaciopestana/soda_arm64/releases/download/soda-office365-r${1:-10}/soda-office365-arm64.zip; mkdir z; (cd z; unzip -q ../r1.zip); R=$(bash z/*/install.sh | grep -oE '^RESULT(ADO)?: .*' | grep -oE '/[^ ]+' | head -1); echo "old runner: $R"
export FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu WINEDEBUG=-all WINEPREFIX=$HOME/.wine-office365
WINEDLLOVERRIDES="winemenubuilder=d;mscoree=d;mshtml=d" $R/bin/wine wineboot -u >/dev/null 2>&1; $R/bin/wineserver -w; cp -r /tmp/fo/drive_c/. "$WINEPREFIX/drive_c/"
python3 - <<'P'
import re
t=open("/tmp/fo/system.reg").read(); s=open("/home/tab/.wine-office365/system.reg",encoding="utf-8",errors="surrogateescape").read()
open("/home/tab/.wine-office365/system.reg","w",encoding="utf-8",errors="surrogateescape").write(s.rstrip("\n")+"\n\n"+t[t.index("["):])
P
mkdir -p .config/office365; printf '{"prefix": "%s", "runner": "%s", "language": "pt-BR", "dpi": 144, "apps": ["word","excel","powerpoint"], "composition": "2108", "fonts": "none"}' "$WINEPREFIX" "$R" > .config/office365/config.json
cp /tmp/fo/focus.exe /tmp/fo/an.exe /tmp/fo/cfs.exe /tmp/fo/colors.ttf /tmp/fo/palette.exe /tmp/fo/first.exe .
W() { WINEDEBUG=-all WINEPREFIX=$HOME/.wine-office365 FEX_APP_CONFIG=$r/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$r/share/fex-emu timeout 90 "$r/bin/wine" "$@" 2>/dev/null | tr -d '\r'; }
AN() { r="$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])')"; echo "  answers with $(basename "$r"): $(W ./an.exe | head -1) / $(W ./cfs.exe colors.ttf) / focus event: $(W ./focus.exe 0 | tail -1)"; WINEPREFIX=$HOME/.wine-office365 "$r/bin/wineserver" -k; WINEPREFIX=$HOME/.wine-office365 "$r/bin/wineserver" -w; }
unset FEX_APP_CONFIG FEX_APP_CONFIG_LOCATION WINEDEBUG WINEPREFIX
echo "@@ adjust"; python3 office/office365.py adjust --no-account --fonts none 2>&1 | tail -60
echo "@@ again"; python3 office/office365.py adjust --no-account --fonts none 2>&1 | grep -i "soda\|runner\|STOP\|Error\|icons\|appear"
O=.local/bin/office365
N() { python3 -c 'import json,os;print("  config:",os.path.basename(json.load(open("/home/tab/.config/office365/config.json"))["runner"]))'; grep -o "soda-[^']*" .config/office365/environment.sh; ls .local/share/office365/runners .local/share/bottles/runners 2>/dev/null; }
N; echo "@@ previous, only that one is here"; $O soda previous; echo "exit $?"; N; $O soda newest | tail -1
P=$HOME/.wine-office365; stampof() { echo "  folder of $(tr -d '\r\n' < $P/.update-timestamp), Soda in use $(stat -c %Y "$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])')/share/wine/wine.inf")"; }
echo "@@ file window"; D=.local/share/office365; ls -l $D/data/file-dialog; ldd $D/data/file-dialog | grep -c "not found"; grep -n "WINE_FILE" $D/launcher/begin.sh
w() { (set +u; APP=WINWORD; eval "$(grep -E "^(unset|\[).*WINE_FILE_DIALOG" $D/launcher/begin.sh)"; echo "  Office gets: ${WINE_FILE_DIALOG:-nothing}"); }
O365_DIR=$HOME/$D; w; $O file-window wine; w; $O file-window ubuntu; w; $O file-window x; echo "  exit $?"; $O status | tail -12
cp /tmp/fo/cfs.exe "$P/drive_c/Program Files/Microsoft Office/root/Office16/WINWORD.EXE"
for w in previous newest; do
  echo "@@ $w, then the launcher"; $O soda $w | tail -1; stampof; r="$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])')"; (xfwm4 > /dev/null 2>&1 & sleep 1); echo "  $(W ./palette.exe | paste -sd" ")"; echo "  $(W ./first.exe | paste -sd" ")"; WINEPREFIX=$P "$r/bin/wineserver" -k; WINEPREFIX=$P "$r/bin/wineserver" -w; s=$SECONDS; (timeout 200 bash ~/.local/share/office365/launcher/launch.sh WINWORD > launch-$w.log 2>&1; echo "  launcher: code $? in $((SECONDS - s)) s") &
  for i in $(seq 40); do sleep 3; pgrep -f install_mono > /dev/null && echo "  MONO is being installed"; jobs -r | grep -q launch || break; done; wait; sed 's/\x1b\[[0-9;]*m//g' launch-$w.log | grep "==>\|error" | cut -c1-160; stampof; ls -d "$P/drive_c/windows/mono" 2>&1 | tail -1
  s=$SECONDS; timeout 200 bash ~/.local/share/office365/launcher/launch.sh WINWORD > launch2.log 2>&1; echo "  second time: $((SECONDS - s)) s, $(grep -c 'up to date' launch2.log) updates"
done
echo "@@ Mono anywhere: $(ls -d "$P/drive_c/windows/mono" 2>/dev/null || echo no)"; echo "@@ clean, Enter"; printf '\n\n' | script -qec "$O clean" /dev/null | tail -8; N
U
chmod 755 /tmp/u.sh; sudo -u tab -H bash /tmp/u.sh ${1:-10}
