#!/bin/bash
# Used by the office-rehearsal workflow: a small X session, the installer, and one screenshot of each app.
set -u
cd ~; mkdir -p shots run; chmod 700 run; export XDG_RUNTIME_DIR=$HOME/run DISPLAY=:9 LIBGL_ALWAYS_SOFTWARE=1
Xvfb :9 -screen 0 1600x1000x24 >/dev/null 2>&1 & sleep 2
cat > sessao.sh <<'EOS'
set -u
openbox >/dev/null 2>&1 &
K=~/.local/share/keyrings; mkdir -p $K
printf '[keyring]\ndisplay-name=Default keyring\nctime=0\nmtime=0\nlock-on-idle=false\nlock-after=false\n' > $K/Default_keyring.keyring; printf Default_keyring > $K/default; chmod 600 $K/*
python3 /usr/local/share/tab-office/office365.py instalar --idioma "$1" --sem-conta --aceito-termos; rc=$?
echo "INSTALLER EXIT $rc"
O=~/.local/bin/office365; $O ver
janelas() { xdotool search --onlyvisible --name . 2>/dev/null | while read -r w; do echo "window: $(xdotool getwindowname "$w" 2>/dev/null)"; done | sort | uniq -c | head -20; }
foto() { import -window root -resize 1100x -quality 55 ~/shots/$1.jpg; }
if [ $rc = 0 ]; then
  for a in word excel powerpoint; do
    $O $a & sleep 100; foto $a
    pgrep -fa '(WINWORD|EXCEL|POWERPNT)\.EXE' | cut -c1-120
    janelas
    $O parar </dev/null; sleep 3
  done
  # what the crash guard found, if it had to act (a clue to the root cause, docs/11)
  grep -ah guardado ~/.cache/office365/reparo-*.txt 2>/dev/null | cut -c1-300
  $O ver; ls -la ~/.cache/office365; cat ~/.cache/office365/menu-*.log; tail -5 ~/.cache/office365/ponte.log
  "$HOME/.local/bin/office365" ajustar --sem-conta | tail -4
else
  foto falha; tail -60 ~/.cache/office365/instalacao.log
fi
exit $rc
EOS
dbus-run-session -- bash sessao.sh "$1"
