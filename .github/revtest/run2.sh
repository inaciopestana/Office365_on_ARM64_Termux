set -u; cd ~; mkdir -p run; chmod 700 run; export XDG_RUNTIME_DIR=$HOME/run DISPLAY=:9; Xvfb :9 -screen 0 800x600x24 >/dev/null 2>&1 & sleep 2
D=/usr/local/share/revtest; export OFFICE365_NAMES=$HOME/names
echo "== names.py"; python3 $D/names.py --show; time python3 $D/names.py 20; echo "rc=$?"; cat $OFFICE365_NAMES
curl -fsSL -o soda.zip https://github.com/inaciopestana/soda_arm64/releases/download/soda-office365-r1/soda-office365-arm64.zip; mkdir z; (cd z; unzip -q ../soda.zip); R=$(bash z/*/install.sh | grep -oE '^RESULTADO: .*' | grep -oE '/[^ ]+' | head -1); echo "runner $R"
export FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu WINEDEBUG=-all WINEDLLOVERRIDES="winemenubuilder=d;mscoree=d;mshtml=d" WINEPREFIX=$HOME/p1
$R/bin/wine wineboot -u >/dev/null 2>&1; $R/bin/wineserver -w
E=$D/revtest.exe; H=officeclient.microsoft.com; export LD_PRELOAD=$D/names.so
echo "== the address names.py found"; for i in 1 2; do WINEDEBUG=+winhttp $R/bin/wine $E $H ecs.office.com 2>&1 | tr -d '\r' | grep -E "connecting to|^REQUEST|ld.so"; done
echo "== 5 addresses of the same kind, one at a time"; for ip in $(getent ahostsv4 $H | awk '{print $1}' | sort -u | head -4); do echo "$ip $H" > $OFFICE365_NAMES; WINEDEBUG=+winhttp $R/bin/wine $E $H 2>&1 | tr -d '\r' | grep -E "connecting to|^REQUEST"; done
echo "== the bad address: must get no answer"; echo "52.109.108.83 $H" > $OFFICE365_NAMES; (sleep 12; grep -i ":01BB 02" /proc/net/tcp | awk '{print "   kernel: waiting for " $3}') & WINEDEBUG=+winhttp timeout 20 $R/bin/wine $E $H 2>&1 | tr -d '\r' | grep -E "connecting to|^REQUEST"; $R/bin/wineserver -k; $R/bin/wineserver -w
echo "== the bad address in an old file: must be ignored"; touch -d '20 minutes ago' $OFFICE365_NAMES; WINEDEBUG=+winhttp $R/bin/wine $E $H 2>&1 | tr -d '\r' | grep -E "connecting to|^REQUEST"
echo "== without the file"; rm $OFFICE365_NAMES; $R/bin/wine $E $H | tr -d '\r'
