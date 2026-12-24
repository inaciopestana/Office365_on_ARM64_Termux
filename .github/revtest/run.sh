set -u; cd ~; mkdir -p run; chmod 700 run; export XDG_RUNTIME_DIR=$HOME/run DISPLAY=:9; Xvfb :9 -screen 0 800x600x24 >/dev/null 2>&1 & sleep 2
curl -fsSL -o soda.zip https://github.com/inaciopestana/soda_arm64/releases/download/soda-office365-r1/soda-office365-arm64.zip; mkdir z; (cd z; unzip -q ../soda.zip); R=$(bash z/*/install.sh | grep -oE '^RESULTADO: .*' | grep -oE '/[^ ]+' | head -1); echo "runner $R"
export FEX_APP_CONFIG=$R/share/fex-emu/Config.json FEX_APP_CONFIG_LOCATION=$R/share/fex-emu WINEDEBUG=-all WINEDLLOVERRIDES="winemenubuilder=d;mscoree=d;mshtml=d"
E=/usr/local/share/revtest/revtest.exe; HOSTS="officeclient.microsoft.com ecs.office.com odc.officeapps.live.com login.live.com fs.microsoft.com"
new() { export WINEPREFIX=$HOME/p$1; $R/bin/wine wineboot -u >/dev/null 2>&1; $R/bin/wineserver -w; echo "===== $2"; }
new 1 "new prefix, revocation on, three runs"; for i in 1 2 3; do $R/bin/wine $E $HOSTS | tr -d '\r'; echo --; done; find $WINEPREFIX -path "*CryptnetUrlCache*" -type f -printf '%TT %s %f\n'; find $WINEPREFIX -iname "*.crl" -printf '%TT %s %f\n'
new 2 "new prefix, revocation off"; NOREV=1 $R/bin/wine $E $HOSTS | tr -d '\r'
new 3 "new prefix, each certificate"; CERTS=1 $R/bin/wine $E $HOSTS | tr -d '\r'
new 4 "new prefix, trace"; WINEDEBUG=+timestamp,+cryptnet,+wininet,warn+winhttp,warn+chain $R/bin/wine $E officeclient.microsoft.com > t.txt 2>&1; wc t.txt; tr -d '\r' < t.txt | grep -vE "wininet:(INTERNET_Load|HTTP_Process|REQ_Query|HTTP_Get|HTTP_InsertCust|INET_)" | grep -E "cryptnet|REQUEST|HttpSend|CommitUrl|HTTP_HttpSendRequest|status|warn|err:|ReadFile" | cut -c1-230 | head -150
