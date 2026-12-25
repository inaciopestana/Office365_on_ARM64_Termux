#!/bin/bash
# Test only: an installation with the fifth published Soda is updated to the sixth one, goes back and returns; then the same with the third one present
set -u; export DEBIAN_FRONTEND=noninteractive
bash office/dependencies.sh pt-BR >/dev/null 2>&1; apt-get install -y -qq --no-install-recommends xvfb dbus-x11 xz-utils shared-mime-info papirus-icon-theme gnome-keyring procps desktop-file-utils >/dev/null 2>&1
mkdir -p /tmp/fo; tar -C /tmp/fo -xJf .github/revtest/fake-office.tar.xz; cp .github/revtest/an.exe .github/revtest/cfs.exe .github/revtest/colors.ttf /tmp/fo/; cp -r office /home/tab/office; chmod -R a+rX /tmp/fo; chown -R tab: /home/tab
cp scripts/chroot/chrome-launch /home/tab/chrome-launch; chown tab: /home/tab/chrome-launch
cat > /tmp/u.sh <<'U'
cd ~; export XDG_CURRENT_DESKTOP=XFCE DISPLAY=:9 XDG_RUNTIME_DIR=$HOME/run LANG=C.UTF-8; mkdir -p -m 700 run
(Xvfb :9 -screen 0 1280x800x24 >/dev/null 2>&1 &); sleep 2
curl -fsSL -o r1.zip https://github.com/inaciopestana/soda_arm64/releases/download/soda-office365-r5/soda-office365-arm64.zip; mkdir z; (cd z; unzip -q ../r1.zip); R=$(bash z/*/install.sh | grep -oE '^RESULT(ADO)?: .*' | grep -oE '/[^ ]+' | head -1); echo "old runner: $R"
export FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu WINEDEBUG=-all WINEPREFIX=$HOME/.wine-office365
WINEDLLOVERRIDES="winemenubuilder=d;mscoree=d;mshtml=d" $R/bin/wine wineboot -u >/dev/null 2>&1; $R/bin/wineserver -w; cp -r /tmp/fo/drive_c/. "$WINEPREFIX/drive_c/"
python3 - <<'P'
import re
t=open("/tmp/fo/system.reg").read(); s=open("/home/tab/.wine-office365/system.reg",encoding="utf-8",errors="surrogateescape").read()
open("/home/tab/.wine-office365/system.reg","w",encoding="utf-8",errors="surrogateescape").write(s.rstrip("\n")+"\n\n"+t[t.index("["):])
P
mkdir -p .config/office365; printf '{"prefix": "%s", "runner": "%s", "language": "pt-BR", "dpi": 144, "apps": ["word","excel","powerpoint"], "composition": "2108", "fonts": "none"}' "$WINEPREFIX" "$R" > .config/office365/config.json
cp /tmp/fo/an.exe /tmp/fo/cfs.exe /tmp/fo/colors.ttf .
AN() { r="$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])')"; echo "  answer with $(basename "$r"): $(WINEDEBUG=-all WINEPREFIX=$HOME/.wine-office365 FEX_APP_CONFIG=$r/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$r/share/fex-emu timeout 90 "$r/bin/wine" ~/an.exe 2>/dev/null | tr -d '\r' | head -1) / $(WINEDEBUG=-all WINEPREFIX=$HOME/.wine-office365 FEX_APP_CONFIG=$r/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$r/share/fex-emu timeout 90 "$r/bin/wine" ./cfs.exe colors.ttf 2>/dev/null | tr -d '\r')"; WINEPREFIX=$HOME/.wine-office365 "$r/bin/wineserver" -k; WINEPREFIX=$HOME/.wine-office365 "$r/bin/wineserver" -w; }
unset FEX_APP_CONFIG FEX_APP_CONFIG_LOCATION WINEDEBUG WINEPREFIX
AN
echo "@@ adjust"; python3 office/office365.py adjust --no-account --fonts none 2>&1 | tail -60
echo "@@ again"; python3 office/office365.py adjust --no-account --fonts none 2>&1 | grep -i "soda\|runner\|STOP\|Error\|icons\|appear"
O=.local/bin/office365
N() { python3 -c 'import json,os;print("  config:",os.path.basename(json.load(open("/home/tab/.config/office365/config.json"))["runner"]))'; grep -o "soda-[^']*" .config/office365/environment.sh; ls .local/share/office365/runners .local/share/bottles/runners 2>/dev/null; }
AN; N; echo "@@ previous, only the fifth one is here"; $O soda previous; echo "exit $?"; AN; N; $O soda newest | tail -1; AN
echo "@@ now with the third one too"; curl -fsSL -o r3.zip https://github.com/inaciopestana/soda_arm64/releases/download/soda-office365-r3/soda-office365-arm64.zip; mkdir z3; (cd z3; unzip -q ../r3.zip); bash z3/*/install.sh "$HOME/.local/share/office365/runners" | tail -1
N; echo "@@ clean, Enter twice"; printf '\n\n' | script -qec "$O clean" /dev/null | tail -12; N
echo "@@ previous"; $O soda previous; echo "exit $?"; AN; N; WINEDEBUG=-all WINEPREFIX=$HOME/.wine-office365 $R/bin/wine reg query 'HKCU\Control Panel\Desktop' /v FontSmoothing 2>/dev/null; $R/bin/wineserver -k
echo "@@ newest"; $O soda newest; echo "exit $?"; AN; N
echo "@@ wrong word"; $O soda x; echo "exit $?"
echo "@@ previous, then adjust"; $O soda previous | tail -1; python3 office/office365.py adjust --no-account --fonts none 2>&1 | grep -i "soda\|STOP\|RESULT"; N
echo "@@ clean, y"; printf 'y\n' | script -qec "$O clean" /dev/null | tail -9; N; $O soda previous; echo "exit $?"
U
chmod 755 /tmp/u.sh; sudo -u tab -H bash /tmp/u.sh
