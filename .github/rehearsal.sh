#!/bin/bash
# Used by the office-rehearsal workflow: a small X session, the installer, and one screenshot of each app.
set -u
cd ~; mkdir -p shots run; chmod 700 run; export XDG_RUNTIME_DIR=$HOME/run DISPLAY=:9 LIBGL_ALWAYS_SOFTWARE=1
Xvfb :9 -screen 0 1600x1000x24 >/dev/null 2>&1 & sleep 2
cat > session.sh <<'EOS'
set -u
openbox >/dev/null 2>&1 &
K=~/.local/share/keyrings; mkdir -p $K
printf '[keyring]\ndisplay-name=Default keyring\nctime=0\nmtime=0\nlock-on-idle=false\nlock-after=false\n' > $K/Default_keyring.keyring; printf Default_keyring > $K/default; chmod 600 $K/*
python3 /usr/local/share/tab-office/office365.py install --language "$1" --no-account --accept-terms; rc=$?
echo "INSTALLER EXIT $rc"
O=~/.local/bin/office365; $O status
windows() { xdotool search --onlyvisible --name . 2>/dev/null | while read -r w; do echo "window: $(xdotool getwindowname "$w" 2>/dev/null)"; done | sort | uniq -c | head -20; }
shot() { import -window root -resize 1100x -quality 55 ~/shots/$1.jpg; }
if [ $rc = 0 ]; then
  for a in word excel powerpoint; do
    $O $a & sleep 100; shot $a
    pgrep -fa '(WINWORD|EXCEL|POWERPNT)\.EXE' | cut -c1-120
    windows
    $O stop </dev/null; sleep 3
  done
  # what the crash guard found, if it had to act (a clue to the root cause, docs/11)
  grep -ah " saved " ~/.cache/office365/repair-*.txt 2>/dev/null | cut -c1-300
  $O status; ls -la ~/.cache/office365; cat ~/.cache/office365/menu-*.log; tail -5 ~/.cache/office365/bridge.log
  "$HOME/.local/bin/office365" adjust --no-account | tail -4
else
  shot failure; tail -60 ~/.cache/office365/install.log
fi
exit $rc
EOS
dbus-run-session -- bash session.sh "$1"
