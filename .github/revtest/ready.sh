#!/bin/bash
# Test only: Wine ready before Office is opened, with the published Soda, a pretend Word and a pretend Click-to-Run service. "$1": tablet = the test for the tablet over the published version | cycle = the new version
set -u; export DEBIAN_FRONTEND=noninteractive; CASE=$1
bash office/dependencies.sh pt-BR >/dev/null 2>&1; apt-get install -y -qq --no-install-recommends xfce4-settings xfwm4 xfconf zenity xdotool x11-xserver-utils x11-utils imagemagick gnome-themes-extra gir1.2-gtk-3.0 dconf-gsettings-backend gsettings-desktop-schemas xvfb dbus-x11 xz-utils shared-mime-info papirus-icon-theme gnome-keyring procps desktop-file-utils libx11-6 >/dev/null 2>&1
mkdir -p /tmp/fo; tar -C /tmp/fo -xJf .github/revtest/fake-office.tar.xz; cp -r .github/revtest/ready /tmp/fo/ready; cp -r office /home/tab/office
git config --global --add safe.directory "$PWD"; git fetch -q --depth 1 origin main; mkdir -p /home/tab/published; git archive FETCH_HEAD office | tar -x -C /home/tab/published; echo "published: $(git rev-parse --short FETCH_HEAD)"
mkdir -p /tmp/fo/ready/files/launcher; cp office/launcher/*.{sh,py} /tmp/fo/ready/files/launcher/; cp office/data/ready.exe /tmp/fo/ready/files/
cp scripts/chroot/chrome-launch /home/tab/chrome-launch; cp scripts/chroot/chrome-launch /home/tab/published/chrome-launch; chmod -R a+rX /tmp/fo; chown -R tab: /home/tab
cat > /tmp/u.sh <<'U'
cd ~; export XDG_CURRENT_DESKTOP=XFCE DISPLAY=:9 XDG_RUNTIME_DIR=$HOME/run LANG=C.UTF-8 CASE=$1; mkdir -p -m 700 run
(Xvfb :9 -screen 0 1280x800x24 >/dev/null 2>&1 &); sleep 2
U=$(python3 -c 'import json;print(json.load(open("office/runner.json"))["url"])'); curl -fsSL -o r1.zip "$U"; mkdir z; (cd z; unzip -q ../r1.zip); R=$(bash z/*/install.sh | grep -oE '^RESULT(ADO)?: .*' | grep -oE '/[^ ]+' | head -1); echo "runner: $R"
P=$HOME/.wine-office365; W() { WINEPREFIX=$P WINEDEBUG=-all FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu WINEDLLOVERRIDES="winemenubuilder=d;mscoree=d;mshtml=d" timeout 200 $R/bin/wine "$@" 2>/dev/null | tr -d '\r'; }
W wineboot -u; WINEPREFIX=$P $R/bin/wineserver -w; cp -r /tmp/fo/drive_c/. "$P/drive_c/"
python3 - <<'Q'
t=open("/tmp/fo/system.reg").read(); f="/home/tab/.wine-office365/system.reg"; s=open(f,encoding="utf-8",errors="surrogateescape").read()
open(f,"w",encoding="utf-8",errors="surrogateescape").write(s.rstrip("\n")+"\n\n"+t[t.index("["):])
Q
cp /tmp/fo/ready/svc.exe $P/drive_c/; W sc create ClickToRunSvc binPath= 'C:\svc.exe' start= auto | tail -1; WINEPREFIX=$P $R/bin/wineserver -k; WINEPREFIX=$P $R/bin/wineserver -w
mkdir -p .config/office365; printf '{"prefix": "%s", "runner": "%s", "language": "pt-BR", "dpi": 144, "apps": ["word","excel","powerpoint"], "composition": "2108", "fonts": "none"}' "$P" "$R" > .config/office365/config.json
SRC=office; [ $CASE != tablet ] || SRC=published/office
[ $CASE = tablet ] || { echo "== the published version first"; dbus-run-session -- python3 published/office/office365.py adjust --no-account --fonts none 2>&1 | tail -1; ls .config/autostart 2>/dev/null; echo "== then this one over it"; }
dbus-run-session -- python3 $SRC/office365.py adjust --no-account --fonts none 2>&1 | tail -22
for a in WINWORD EXCEL POWERPNT; do cp /tmp/fo/ready/app.exe "$P/drive_c/Program Files/Microsoft Office/root/Office16/$a.EXE"; done; sleep 8
timeout -k 5 420 dbus-run-session -- bash /tmp/fo/ready/$CASE.sh 2>&1 | grep --line-buffered -av "Gtk-\|dconf\|^$\|WARNING\|defunct"
U
cat > /tmp/fo/ready/tablet.sh <<'U'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3; find ~/.local/share/office365 ~/.config/office365 -type f -not -path "*/runners/*" | sort | xargs md5sum > before
OUT=$HOME/ready.txt bash /tmp/fo/ready/ready-test.sh; echo; grep "^DETAIL" ready.txt | sed -n '1,2p;/MB/p' | cut -c1-600; grep "Click-to-Run" ready.txt | head -2
echo "left: [$(pgrep -af 'wineserver|ready|identity' | cut -c1-80)]"; find ~/.local/share/office365 ~/.config/office365 -type f -not -path "*/runners/*" -not -path "*__pycache__*" | sort | xargs md5sum | diff - before; ls ~/office-ready-trial
U
cp -r .github/revtest/stk /tmp/fo/stk
cp -r .github/revtest/pal /tmp/fo/pal
cp -r .github/revtest/svc /tmp/fo/svc
cp -r .github/revtest/fold /tmp/fo/fold
cp -r .github/revtest/op /tmp/fo/op
cat > /tmp/fo/ready/ask.sh <<'U'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3; P=~/.wine-office365; export OFFICE365_READY_WAIT=3; O="$P/drive_c/Program Files/Microsoft Office/root/Office16"; D=~/.local/share/office365; C=~/.cache/office365
for a in WINWORD EXCEL; do cp /tmp/fo/op/word-x86_64.exe "$O/$a.EXE"; done; cp /tmp/fo/op/ppt-x86_64.exe "$O/POWERPNT.EXE"; cp /tmp/fo/op/lib-x86_64.dll "$O/AppvIsvSubsystems64.dll"
ready() { for i in $(seq 60); do [ -s $C/ready ] && bash $D/launcher/ready-state.sh > /dev/null && [ "$(sed -n 4p $C/ready)" != used ] && break; sleep 1; done; }
one() { t=$(cut -d" " -f1 /proc/uptime); setsid bash $D/launcher/open.sh $1 > /dev/null 2>&1 < /dev/null & python3 /tmp/fo/op/office-opening/files/watch.py open $1 $P $t x | grep "first window"; sleep 5; WINEPREFIX=$P WINEDEBUG=-all $R/bin/wine taskkill /IM $1.EXE > /dev/null 2>&1; sleep 2; }
R=$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])'); basename $R; for a in WINWORD EXCEL POWERPNT; do ready; sleep 4; echo "$a"; one $a; done; ls "$O"; ready; .local/bin/office365 stop | tail -1
echo "without asking:"; mv $D/data/ask.exe ask.off; bash $D/launcher/ready.sh now; for a in WINWORD POWERPNT; do ready; sleep 4; echo "$a"; one $a; done; mv ask.off $D/data/ask.exe; .local/bin/office365 stop | tail -1
U
cat > /tmp/fo/ready/opening.sh <<'U'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3; P=~/.wine-office365; export OFFICE365_READY_WAIT=3; O="$P/drive_c/Program Files/Microsoft Office/root/Office16"; mkdir -p out
for a in WINWORD EXCEL; do cp /tmp/fo/op/word-x86_64.exe "$O/$a.EXE"; done; cp /tmp/fo/op/ppt-x86_64.exe "$O/POWERPNT.EXE"; cp /tmp/fo/op/lib-x86_64.dll "$O/AppvIsvSubsystems64.dll"; cp /tmp/fo/op/conv.exe "$O/Wordconv.exe"
R=$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])'); S() { (cd $R; find . -type f -path "*aarch64*" \( -name "ntdll.*" -o -name "kernelbase.*" -o -name "win32u.*" -o -name "d2d1.*" \) -exec sha256sum {} +; ls; ls "$O"); }; S > s0
SVC=svc.exe OUT=$HOME/out bash /tmp/fo/op/office-opening/opening.sh; S | diff s0 - && echo "everything is as before"; cd out; unzip -o -q opening.zip; ls -la; grep -c "^T" *.stacks; cd ..
echo "== interrupted in the middle"; (sleep 60; pkill -INT -f op/office-opening/opening.sh) & SVC=svc.exe OUT=$HOME/out bash /tmp/fo/op/office-opening/opening.sh | tail -5; S | diff s0 - && echo "everything is as before"
echo "== killed in the middle, then again"; (sleep 45; pkill -KILL -f op/office-opening/opening.sh) & SVC=svc.exe OUT=$HOME/out bash /tmp/fo/op/office-opening/opening.sh | tail -3; sleep 12; S | diff s0 - | grep -c "^>"; for a in WINWORD EXCEL POWERPNT; do WINEPREFIX=$P $R/bin/wine taskkill /IM $a.EXE > /dev/null 2>&1; done; sleep 6; SVC=svc.exe OUT=$HOME/out bash /tmp/fo/op/office-opening/opening.sh | tail -6; S | diff s0 - && echo "everything is as before"; .local/bin/office365 stop | tail -1
U
cat > /tmp/fo/ready/folders.sh <<'U'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3; P=~/.wine-office365; export OFFICE365_READY_WAIT=3; O="$P/drive_c/Program Files/Microsoft Office/root/Office16"; mkdir -p out "$P/drive_c/secret folder"; : > "$P/drive_c/secret folder/my contract.docx"
for a in WINWORD EXCEL POWERPNT; do cp /tmp/fo/fold/list-aarch64.exe "$O/$a.EXE"; done
OUT=$HOME/out bash /tmp/fo/fold/office-folders/folders.sh; cd out; unzip -o -q folders.zip; ls -la; head -30 WINWORD-folders.txt | cut -c1-170; cat times.txt | tail -2; grep -i "contract\|secret\|private\|report" *.txt; grep -c "trace:file" ~/.cache/office365/opening-*.log; cd ..; .local/bin/office365 stop | tail -1
U
cat > /tmp/fo/ready/service.sh <<'U'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3; P=~/.wine-office365; export OFFICE365_READY_WAIT=3; O="$P/drive_c/Program Files/Microsoft Office/root/Office16"
cp /tmp/fo/svc/word-aarch64.exe "$O/WINWORD.EXE"; cp /tmp/fo/svc/lib-x86_64.dll "$O/AppvIsvSubsystems64.dll"; mkdir -p out
SVC=svc.exe OUT=$HOME/out bash /tmp/fo/svc/office-service/service.sh; cd out; unzip -o -q service.zip; ls -la; head -c 600 2-asked.stacks; cd ..; sleep 10; bash ~/.local/share/office365/launcher/ready-state.sh; .local/bin/office365 stop | tail -1
U
cat > /tmp/fo/ready/palette.sh <<'U'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3; P=~/.wine-office365; R=$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])'); S=$R/lib/wine/aarch64-unix/win32u.so; export OFFICE365_READY_WAIT=3
cp /tmp/fo/pal/ppt-aarch64.exe "$P/drive_c/Program Files/Microsoft Office/root/Office16/POWERPNT.EXE"; sha256sum $S; ls $(dirname $S) > l0; mkdir -p out
SVC=svc.exe OUT=$HOME/out bash /tmp/fo/pal/office-palette/palette.sh; sha256sum $S; ls $(dirname $S) | diff - l0 && echo "no file left in Soda"; cd out; unzip -o -q palette.zip; ls -la; cat soda.txt; head -c 900 word-service.stacks; echo; grep -c "^T" *.stacks; cd ..
echo "== interrupted in the middle"; (sleep 45; pkill -INT -f pal/office-palette/palette.sh) & SVC=svc.exe OUT=$HOME/out bash /tmp/fo/pal/office-palette/palette.sh | tail -4; sha256sum $S; ls $(dirname $S) | diff - l0 && echo "no file left in Soda"; bash ~/.local/share/office365/launcher/ready-state.sh; .local/bin/office365 stop | tail -1
U
cat > /tmp/fo/ready/stack.sh <<'U'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3; P=~/.wine-office365
cp /tmp/fo/stk/waiter.exe "$P/drive_c/Program Files/Microsoft Office/root/Office16/POWERPNT.EXE"; mkdir -p out; OUT=$HOME/out bash /tmp/fo/stk/office-powerpoint/ppt-wait.sh; ls -la out; cd out; unzip -o -q ppt-wait.zip; ls -la; cat ppt-1.txt ppt-1.clock soda.txt; grep -v "^M " ppt-1.stacks | cut -c1-400 | head -120; grep -c "" ppt-1.stacks word.stacks
U
cat > /tmp/fo/ready/options.sh <<'U'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3; D=~/.local/share/office365; C=~/.cache/office365; P=~/.wine-office365; O=.local/bin/office365; export OFFICE365_READY_WAIT=3 OFFICE365_EARLY=2
R=$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])'); W() { WINEPREFIX=$P WINEDEBUG=-all FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu timeout 60 $R/bin/wine "$@" 2>/dev/null | tr -d '\r'; }
st() { python3 -c "
import sys; sys.path.insert(0, '$HOME/.local/share/office365'); import office365 as o; o.load(); print('   ', ' '.join('%s=%s' % x for x in o.state().items()))"; }
echo "== menu"; cat ~/.local/share/applications/office365-settings.desktop; cat ~/.config/menus/applications-merged/office365.menu | sed -n '/Layout/,/Layout/p'; desktop-file-validate ~/.local/share/applications/office365-settings.desktop && echo valid
st; cp ~/.config/mimeapps.list m0
for c in "double-click off" "scale 125" "smooth-letters off" "controllers on" "log on" "file-window wine" "ready off" "cloud-fonts none"; do t=$(date +%s%3N); echo "$c: $($O $c 2>&1 | tail -1 | cut -c1-90) ($(( $(date +%s%3N) - t )) ms)"; done; st; grep -c office365 ~/.config/mimeapps.list
echo "== an update keeps the choices"; python3 office/office365.py adjust --no-account 2>&1 | tail -3; st
for c in "double-click on" "scale 150" "smooth-letters on" "controllers off" "log off" "file-window ubuntu" "ready on" "cloud-fonts all"; do echo "$c: $($O $c 2>&1 | tail -1 | cut -c1-90)"; done; st; diff m0 ~/.config/mimeapps.list && echo "same file associations as in the beginning"
echo "== the window"; date +%T; python3 $D/launcher/settings.py > set.log 2>&1 & sleep 5; X=$(xdotool search --name "Configura" | tail -1); echo "window: [$X]"; ps aux | grep settings.py | head -3; xdotool getwindowgeometry $X; timeout 5 xprop -id $X WM_CLASS; cat set.log
timeout 10 import -window "${X:-none}" a.png; echo "== click: controllers"; eval $(xdotool getwindowgeometry --shell $X); echo $WIDTH x $HEIGHT
python3 - <<'Q'
import gi
gi.require_version("Gtk", "3.0"); from gi.repository import Gtk; print("GTK", Gtk.get_major_version(), Gtk.get_minor_version())
Q
xdotool windowfocus $X; xdotool key Tab; sleep 0.3; xdotool key space; sleep 8; st; timeout 10 import -window "${X:-none}" b.png; xdotool key space; sleep 9; st; convert a.png b.png +append -resize 1400x -colors 32 ab.png; echo "IMGBEGIN"; base64 -w 200 ab.png | sed 's/^/IMG /'; echo IMGEND
setsid bash $D/launcher/open.sh WINWORD > /dev/null 2>&1 < /dev/null & sleep 4; timeout 10 import -window "${X:-none}" c.png; $O scale 200; W taskkill /IM WINWORD.EXE > /dev/null; sleep 6; pkill -f launcher/settings.py; $O stop | tail -1
U
cat > /tmp/fo/ready/cycle.sh <<'U'
xfsettingsd >/dev/null 2>&1 & xfwm4 >/dev/null 2>&1 & sleep 3; D=~/.local/share/office365; C=~/.cache/office365; P=~/.wine-office365; R=$(python3 -c 'import json;print(json.load(open("/home/tab/.config/office365/config.json"))["runner"])'); O=.local/bin/office365; export OFFICE365_READY_WAIT=3 OFFICE365_EARLY=2
W() { WINEPREFIX=$P WINEDEBUG=-all FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu timeout 60 $R/bin/wine "$@" 2>/dev/null | tr -d '\r'; }
all() { for p in $(ls /proc | grep -E '^[0-9]+$'); do tr '\0' '\n' 2>/dev/null < /proc/$p/environ | grep -qxF "WINEPREFIX=$P" && [ -n "$(tr -d "\0" < /proc/$p/cmdline)" ] && echo "$p $(tr '\0' ' ' < /proc/$p/cmdline | cut -c1-70)"; done; pgrep -af "wineserver|identity_ui --serve" | grep -v defunct | cut -c1-60; }
seen() { tail -n ${1:-1} $P/drive_c/seen.txt | tr -d '\r'; }
click() { local t0=$(date +%s%3N); setsid bash $D/launcher/open.sh $1 > /dev/null 2>&1 < /dev/null & for i in $(seq 800); do xdotool search --onlyvisible --class "steam_app_office365-${1,,}" > /tmp/win 2>/dev/null; [ -s /tmp/win ] && break; sleep 0.05; done; t0=$(( $(date +%s%3N) - t0 )); sleep 0.4; echo "  $1: window $t0 ms after the click; $(seen)"; }
shut() { sleep 2.5; for a in WINWORD EXCEL POWERPNT; do pgrep -f "Office16.$a" > /dev/null && W taskkill /IM $a.EXE > /dev/null; done; for i in $(seq 100); do pgrep -f "Office16.[A-Z]+\.EXE" > /dev/null || return; sleep 0.1; done; echo "  did not close"; }
again() { for i in $(seq 40); do sleep 1; bash $D/launcher/ready-state.sh > /dev/null && [ "$(sed -n 4p $C/ready)" != used ] && { echo "  ready again after $i s"; return; }; done; echo "  NOT ready again"; }
ls -l $D/data/ready.exe ~/.config/autostart; echo "== after adjust"; again; $O ready status; cat $C/ready.log; $O stop | tail -1; sleep 1; echo "  after stop: [$(all)]"
echo "== 1. nothing prepared"; click WINWORD; shut; again
echo "== 2. prepared"; click WINWORD; shut; echo "== 3. again after 1 s"; sleep 1; click WINWORD; echo "== 4. Excel beside it"; click EXCEL; a=$(all | sort | md5sum); for x in now closed end; do bash $D/launcher/ready.sh $x; done; [ "$a" = "$(all | sort | md5sum)" ] && echo "  ready.sh with apps open: same processes"; shut; again
echo "== 5. crash while opening"; : > $P/drive_c/crash; click WINWORD; sleep 1; seen 2 | sed 's/^/    /'; ls $C | grep crash; shut; again
echo "== 6. ready.exe dies"; kill $(sed -n 1p $C/ready); sleep 1; click WINWORD; shut; again
echo "== 7. the bridge dies"; kill $(cat /tmp/office365-bridge-$(id -u)/bridge.pid); sleep 1; click WINWORD; echo "  bridges: $(pgrep -fc 'identity_ui --serve')"; shut; again
echo "== 8. a click while it is being prepared"; bash $D/launcher/ready.sh end; (bash $D/launcher/ready.sh now &); sleep 0.7; click WINWORD; shut; again
echo "== 9. two clicks together"; (click EXCEL &); sleep 0.05; click WINWORD; sleep 1; pgrep -fc "Office16.[A-Z]+\.EXE"; shut; again
echo "== 10. dark desktop since it was prepared"; xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Adwaita-dark; sleep 1; python3 $D/launcher/theme.py; click WINWORD; shut; again
echo "== 11. a file with spaces, from the file manager"; echo x > "$HOME/My file ç.docx"; setsid bash $D/launcher/open-file.sh WINWORD "$HOME/My file ç.docx" > /dev/null 2>&1 < /dev/null & sleep 6; seen; shut; again
echo "== 12. commands"; $O log on; again; $O log off | tail -1; again; $O ready off; $O ready status; echo "  left: [$(all)]"; ls ~/.config/autostart; click WINWORD; shut; sleep 8; $O ready on; ls ~/.config/autostart
echo "== 13. cost while waiting"; python3 /tmp/fo/ready/watch.py idle $P 30 | grep "winedevice\|waiting"
echo "== 13b. the same, looking for game controllers as before"; $O stop | tail -1; K='HKLM\System\ControlSet001\Services\winebus'; W reg query "$K" | grep -i "sdl\|Disable"; for v in "Enable SDL" DisableInput DisableHidraw; do W reg delete "$K" /v "$v" /f > /dev/null; done; WINEPREFIX=$P $R/bin/wineserver -k; $O ready on; python3 /tmp/fo/ready/watch.py idle $P 30 | grep "winedevice\|waiting"; $O ready status
echo "== 13c. a new monitor while it waits"; xrandr --setmonitor left 640/200x800/200+0+0 screen; click WINWORD; shut; again; click WINWORD; shut; again; xrandr --delmonitor left
echo "== 14. logout: TERM to everything"; t=$(date +%s%3N); kill -INT $(pgrep -x wineserver); for i in $(seq 10); do pgrep -x wineserver > /dev/null || break; sleep 0.5; done; echo "  after the server: [$(all)]"; kill $(all | cut -d' ' -f1 | sort -u); for i in $(seq 150); do [ -z "$(all)" ] && break; sleep 0.1; done; echo "  ended after $(( $(date +%s%3N) - t )) ms: [$(all)]"; tail -c 200 $P/user.reg | wc -c
echo "== 15. login"; time bash $D/launcher/ready.sh login; $O ready status; $O stop | tail -1
U
chmod -R a+rX /tmp/u.sh /tmp/fo; sudo -u tab -H bash /tmp/u.sh $CASE
