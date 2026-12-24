#!/bin/bash
# Test only: an installation with the second published Soda is updated to the third one
set -u; export DEBIAN_FRONTEND=noninteractive
bash office/dependencies.sh pt-BR >/dev/null 2>&1; apt-get install -y -qq --no-install-recommends xvfb dbus-x11 xz-utils shared-mime-info papirus-icon-theme gnome-keyring procps desktop-file-utils >/dev/null 2>&1
mkdir -p /tmp/fo; tar -C /tmp/fo -xJf .github/revtest/fake-office.tar.xz; cp -r office /home/tab/office; chmod -R a+rX /tmp/fo; chown -R tab: /home/tab
cp scripts/chroot/chrome-launch /home/tab/chrome-launch; chown tab: /home/tab/chrome-launch
cat > /tmp/u.sh <<'U'
cd ~; export XDG_CURRENT_DESKTOP=XFCE DISPLAY=:9 XDG_RUNTIME_DIR=$HOME/run LANG=C.UTF-8; mkdir -p -m 700 run
(Xvfb :9 -screen 0 1280x800x24 >/dev/null 2>&1 &); sleep 2
curl -fsSL -o r1.zip https://github.com/inaciopestana/soda_arm64/releases/download/soda-office365-r2/soda-office365-arm64.zip; mkdir z; (cd z; unzip -q ../r1.zip); R=$(bash z/*/install.sh | grep -oE '^RESULT(ADO)?: .*' | grep -oE '/[^ ]+' | head -1); echo "old runner: $R"
export FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu WINEDEBUG=-all WINEPREFIX=$HOME/.wine-office365
WINEDLLOVERRIDES="winemenubuilder=d;mscoree=d;mshtml=d" $R/bin/wine wineboot -u >/dev/null 2>&1; $R/bin/wineserver -w; cp -r /tmp/fo/drive_c/. "$WINEPREFIX/drive_c/"
python3 - <<'P'
import re
t=open("/tmp/fo/system.reg").read(); s=open("/home/tab/.wine-office365/system.reg",encoding="utf-8",errors="surrogateescape").read()
open("/home/tab/.wine-office365/system.reg","w",encoding="utf-8",errors="surrogateescape").write(s.rstrip("\n")+"\n\n"+t[t.index("["):])
P
mkdir -p .config/office365; printf '{"prefix": "%s", "runner": "%s", "language": "pt-BR", "dpi": 144, "apps": ["word","excel","powerpoint"], "composition": "2108", "fonts": "none"}' "$WINEPREFIX" "$R" > .config/office365/config.json
unset FEX_APP_CONFIG FEX_APP_CONFIG_LOCATION WINEDEBUG WINEPREFIX
echo "@@ adjust"; python3 office/office365.py adjust --no-account --fonts none 2>&1 | tail -60
echo "@@ again"; python3 office/office365.py adjust --no-account --fonts none 2>&1 | grep -i "soda\|runner\|STOP\|Error\|icons\|appear"
O=.local/bin/office365
echo "@@ clean"; du -sh .cache .wine-office365 .local/share/office365/runners; printf '\n' | script -qec "$O clean" /dev/null; du -sh .cache .local/share/office365/runners; find .cache -type f -size +100k
echo "@@ adjust after cleaning"; python3 office/office365.py adjust --no-account --fonts none 2>&1 | grep -v "^  Soda *[0-9]" | tail -22; find .cache -type f -size +100k
cat .config/office365/config.json; ls .local/share/office365/runners; python3 - <<'P'
import json,os,hashlib
R=json.load(open("/home/tab/.config/office365/config.json"))["runner"]; print(os.path.basename(R))
P
grep -a "SmoothText\|windows.ui" .wine-office365/user.reg .wine-office365/system.reg | sort | uniq -c | head -20
U
chmod 755 /tmp/u.sh; sudo -u tab -H bash /tmp/u.sh
