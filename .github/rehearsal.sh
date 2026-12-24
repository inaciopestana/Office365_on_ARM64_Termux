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
python3 /usr/local/share/tab-office/office365.py instalar --idioma "$1" --sem-conta; rc=$?
echo "INSTALLER EXIT $rc"
O=~/.local/bin/office365; $O ver
janelas() { xdotool search --onlyvisible --name . 2>/dev/null | while read -r w; do echo "window: $(xdotool getwindowname "$w" 2>/dev/null)"; done | sort | uniq -c | head -20; }
foto() { import -window root -resize 1100x -quality 55 ~/shots/$1.jpg; }
if [ $rc = 0 ]; then
  mkdir -p ~/Documents
  for a in word excel powerpoint; do
    $O $a & sleep 90; foto $a-1-opened
    pgrep -fa '(WINWORD|EXCEL|POWERPNT)\.EXE' | cut -c1-120
    janelas
    # close the sign-in invitation, create a new document, type, save it on this machine
    xdotool mousemove 1505 77 click 1; sleep 8; foto $a-2-start
    xdotool key ctrl+n; sleep 20
    [ $a = powerpoint ] && { xdotool mousemove 900 500 click 1; sleep 2; }
    xdotool type --delay 80 "Teste 123 rehearsal"; sleep 3; [ $a = excel ] && xdotool key Return; sleep 3; foto $a-3-typed
    xdotool key F12; sleep 15; foto $a-4-save-as
    xdotool type --delay 80 "ensaio-$a"; sleep 1; xdotool key Return; sleep 15; foto $a-5-saved
    janelas
    $O parar </dev/null; sleep 3
  done
  echo "FILES SAVED:"; find ~ -name 'ensaio-*' -not -path '*/shots/*' -exec ls -la {} +
  for f in $(find ~ -name 'ensaio-*.???x' -not -path '*/shots/*'); do echo "$f: $(unzip -l "$f" | tail -1), text found: $(unzip -p "$f" | grep -ac 'Teste 123')"; done
  $O ver; ls -la ~/.cache/office365; cat ~/.cache/office365/menu-*.log; tail -5 ~/.cache/office365/ponte.log
  "$HOME/.local/bin/office365" ajustar --sem-conta | tail -4
else
  foto falha; tail -60 ~/.cache/office365/instalacao.log
fi
exit $rc
EOS
dbus-run-session -- bash sessao.sh "$1"
