#!/usr/bin/env bash
# Prepara um prefixo do Wine e roda nele o Office Deployment Tool da Microsoft (Click-to-Run).
# uso: instala-odt.sh PREFIXO PASTA_DO_ODT PASTA_DO_RUNNER      (quem chama e o office365.py)
# Os componentes, os overrides e o servico sao os mesmos da dependencia "office-runtime" e do instalador do
# Office do Bottles (https://github.com/bottlesdevs/dependencies e /programs); aqui eles entram sem o Bottles.
set -uo pipefail
say()  { printf '==> %s\n' "$*"; }
warn() { printf '[aviso] %s\n' "$*"; }
die()  { printf '[erro] %s\n' "$*"; exit 1; }
[ $# -eq 3 ] || die "uso: instala-odt.sh PREFIXO PASTA_DO_ODT PASTA_DO_RUNNER"
export WINEPREFIX="$1"; ODT="$2"; RUNNER="$3"
export WINEDEBUG=-all WINEDLLOVERRIDES="winemenubuilder=d" PATH="$RUNNER/bin:$PATH"
W() { "$RUNNER/bin/wine" "$@"; }
C="$WINEPREFIX/drive_c"; SYS64="$C/windows/system32"; SYS32="$C/windows/syswow64"
OFFICE16="$C/Program Files/Microsoft Office/root/Office16"
[ -d "$SYS32" ] || die "o prefixo precisa ser de 64 bits: $WINEPREFIX"
[ -f "$ODT/setup.exe" ] && [ -f "$ODT/configuration.xml" ] || die "faltam setup.exe e configuration.xml em $ODT"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/office365/componentes"; mkdir -p "$CACHE"
WORK="$(mktemp -d "$CACHE/trabalho.XXXXXX")"; PROG=""
trap '[ -n "$PROG" ] && kill "$PROG" 2>/dev/null; rm -rf "${WORK:?}"' EXIT

dl() {  # dl URL ARQUIVO MD5: baixa (continua de onde parou) e confere
  local out="$CACHE/$2"
  [ -f "$out" ] && [ "$(md5sum "$out" | cut -d' ' -f1)" = "$3" ] && return 0
  echo "baixando $2"
  curl -fsSL --retry 3 -C - -o "$out" "$1" || { rm -f "${out:?}"; curl -fsSL --retry 3 -o "$out" "$1" || return 1; }
  [ "$(md5sum "$out" | cut -d' ' -f1)" = "$3" ] || { warn "$2 veio diferente do esperado"; rm -f "${out:?}"; return 1; }
}
tira() {  # tira ORIGEM NOME_NO_CAB PASTA NOME: um arquivo de dentro de um .cab/.exe/.msi
  local t f; t="$(mktemp -d "$WORK/x.XXXXXX")"
  cabextract -q -d "$t" -F "$2" "$1" >/dev/null 2>&1
  f="$(find "$t" -type f | head -n1)"
  [ -n "$f" ] || { warn "nao achei $2 em $(basename "$1")"; return 1; }
  install -D -m 0644 "$f" "$3/$4"
}
ovr() { W reg add 'HKCU\Software\Wine\DllOverrides' /v "$1" /t REG_SZ /d "$2" /f >/dev/null; }

say "Componentes da Microsoft: offreg (sem ele o instalador da erro 30117-47)"
M=https://download.microsoft.com/download/41fb59c2-1723-45f9-a270-96b73ad58233/KIT_BUNDLE_WDK_MEDIACREATION/Installers
dl "$M/a3e6d952abf6ea4c57299ff3ea47fac9.cab" offreg64.cab d92cb05a377bdce8f16dec2f9dff3863 \
  && tira "$CACHE/offreg64.cab" fil98360233e3e2718ab4ba73c2e80f5954 "$SYS64" offreg.dll || die "nao consegui o offreg.dll de 64 bits"
dl "$M/d2303186aad40bc4d581da29ff1e5074.cab" offreg32.cab ee65c301c12193959b6a839f965e4075 \
  && tira "$CACHE/offreg32.cab" fild65dc69c2f134bed2ada78fa942b3548 "$SYS32" offreg.dll || warn "sem o offreg.dll de 32 bits"

say "Componentes da Microsoft: msxml6 (sem ele, erro 30088-45 aos 66%)"
dl https://download.microsoft.com/download/2/7/7/277681BE-4048-4A58-ABBA-259C465B1699/msxml6-KB2957482-enu-amd64.exe \
  msxml6.exe 7efa46a2a22a00b2df30c84d269caef3 || die "nao consegui o msxml6"
tira "$CACHE/msxml6.exe" msxml6.msi "$WORK" msxml6.msi || die "msxml6.msi"
for f in msxml6 msxml6r; do
  tira "$WORK/msxml6.msi" "$f.dll.86F857F6_A743_463D_B2FE_98CB5F727E09" "$SYS32" "$f.dll" || warn "$f de 32 bits"
  tira "$WORK/msxml6.msi" "$f.dll.1ECC0691_D2EB_4A33_9CBF_5487E5CB17DB" "$SYS64" "$f.dll" || die "$f de 64 bits"
done

say "Componentes da Microsoft: msls31 e cmd.exe (opcionais)"
dl https://proxy.usebottles.com/redistributable/dependencies/InstMsiW.exe InstMsiW.exe 53820efbc952107ee1a38be6cd5aa3f0 \
  && tira "$CACHE/InstMsiW.exe" msls31.dll "$SYS32" msls31.dll || warn "sem o msls31"
dl https://am.net/lib/tools/Microsoft/nt/2000/SP4Archive/Q811493_W2K_SP4_X86_EN.exe Q811493.exe e6fc7d6603cbacbcad1ec62d9b6f4018 \
  && tira "$CACHE/Q811493.exe" cmd.exe "$SYS32" cmd.exe || warn "sem o cmd.exe nativo"

say "Ajustes do Wine para o instalador"
ovr '*cmd.exe' native,builtin; ovr '*msxml6' native,builtin; ovr msxml6r native,builtin; ovr msls31 native,builtin
ovr '*riched20' native,builtin; ovr t2embed native,builtin; ovr sppc builtin; ovr winscard builtin
W winecfg -v win10 >/dev/null 2>&1 || warn "winecfg -v win10 falhou"
W sc create ClickToRunSvc binPath= '"C:\Program Files\Common Files\Microsoft Shared\ClickToRun\OfficeClickToRun.exe" /service' \
  DisplayName= 'Microsoft Office Click-to-Run Service' start= auto type= own error= normal >/dev/null 2>&1 || true

say "Instalando o Office"
RUN="$C/windows/temp/office-deployment-tool"; mkdir -p "$RUN"
cp -f "$ODT/setup.exe" "$RUN/setup.exe"; cp -f "$ODT/configuration.xml" "$RUN/office-config.xml"
# o andamento sai do registro (UTF-16) do proprio instalador
( while sleep 15; do
    l="$(ls -t "$C"/users/*/AppData/Local/Temp/*-????????-????*.log 2>/dev/null | head -n1)"
    [ -n "$l" ] && iconv -f UTF-16LE -t UTF-8 "$l" 2>/dev/null | grep -o 'total progress is now [0-9]*' | tail -n1
  done ) & PROG=$!
( cd "$RUN" && W setup.exe /configure office-config.xml ); rc=$?
kill "$PROG" 2>/dev/null; PROG=""
echo "setup.exe terminou (codigo $rc)"
sleep 5
if [ ! -f "$OFFICE16/WINWORD.EXE" ]; then
  for l in $(ls -t "$C"/users/*/AppData/Local/Temp/*-????????-????*.log 2>/dev/null | head -n3); do
    iconv -f UTF-16LE -t UTF-8 "$l" | grep -nE 'Task failure|Non Task Error|"Success": false' | head -n10
  done
  die "o WINWORD.EXE nao foi criado (30088-45 = msxml6, 30117-47 = offreg)"
fi

say "Passos finais"
CTR="$C/Program Files/Common Files/Microsoft Shared/ClickToRun"
for f in AppvIsvSubsystems64.dll C2R64.dll; do
  [ -f "$CTR/$f" ] && install -m 0644 "$CTR/$f" "$OFFICE16/$f" || warn "$f nao encontrado em ClickToRun"
done
ovr sppc builtin,native
for p in $(grep -oE 'Product ID="[^"]+"' "$ODT/configuration.xml" | cut -d'"' -f2); do
  W reg add 'HKCU\Software\Microsoft\Office\16.0\Common\Licensing\LicensingNext' /v "$p" /t REG_DWORD /d 2 /f >/dev/null
done
W reg add 'HKCU\Software\Wine\Direct3D' /v MaxVersionGL /t REG_DWORD /d 0x30002 /f >/dev/null
"$RUNNER/bin/wineserver" -k 2>/dev/null; "$RUNNER/bin/wineserver" -w 2>/dev/null
say "Pronto"
