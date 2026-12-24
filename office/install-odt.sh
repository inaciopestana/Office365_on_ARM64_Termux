#!/usr/bin/env bash
# Prepares a Wine prefix and runs Microsoft's Office Deployment Tool (Click-to-Run) in it.
# usage: install-odt.sh PREFIX ODT_FOLDER RUNNER_FOLDER PROGRAM...     (called by office365.py; PROGRAM: WINWORD EXCEL ...)
# The components, the overrides and the service are those of the "office-runtime" dependency and of the Office
# installer of Bottles (https://github.com/bottlesdevs/dependencies and /programs); here they are set up without Bottles.
set -uo pipefail
say()  { printf '==> %s\n' "$*"; }
warn() { printf '[warning] %s\n' "$*"; }
die()  { printf '[error] %s\n' "$*"; exit 1; }
[ $# -ge 4 ] || die "usage: install-odt.sh PREFIX ODT_FOLDER RUNNER_FOLDER PROGRAM..."
export WINEPREFIX="$1"; ODT="$2"; RUNNER="$3"
export WINEDEBUG=-all WINEDLLOVERRIDES="winemenubuilder=d" PATH="$RUNNER/bin:$PATH"
W() { "$RUNNER/bin/wine" "$@"; }
C="$WINEPREFIX/drive_c"; SYS64="$C/windows/system32"; SYS32="$C/windows/syswow64"
OFFICE16="$C/Program Files/Microsoft Office/root/Office16"
[ -d "$SYS32" ] || die "the prefix must be 64-bit: $WINEPREFIX"
[ -f "$ODT/setup.exe" ] && [ -f "$ODT/configuration.xml" ] || die "setup.exe and configuration.xml are missing in $ODT"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/office365/components"; mkdir -p "$CACHE"
WORK="$(mktemp -d "$CACHE/work.XXXXXX")"; PROG=""
trap '[ -n "$PROG" ] && kill "$PROG" 2>/dev/null; rm -rf "${WORK:?}"' EXIT

dl() {  # dl URL FILE MD5: downloads (continues where it stopped) and checks
  local out="$CACHE/$2"
  [ -f "$out" ] && [ "$(md5sum "$out" | cut -d' ' -f1)" = "$3" ] && return 0
  echo "downloading $2"
  curl -fsSL --retry 3 -C - -o "$out" "$1" || { rm -f "${out:?}"; curl -fsSL --retry 3 -o "$out" "$1" || return 1; }
  [ "$(md5sum "$out" | cut -d' ' -f1)" = "$3" ] || { warn "$2 is not the expected file"; rm -f "${out:?}"; return 1; }
}
take() {  # take SOURCE NAME_IN_CAB FOLDER NAME: one file from inside a .cab/.exe/.msi
  local t f; t="$(mktemp -d "$WORK/x.XXXXXX")"
  cabextract -q -d "$t" -F "$2" "$1" >/dev/null 2>&1
  f="$(find "$t" -type f | head -n1)"
  [ -n "$f" ] || { warn "$2 not found in $(basename "$1")"; return 1; }
  install -D -m 0644 "$f" "$3/$4"
}
ovr() { W reg add 'HKCU\Software\Wine\DllOverrides' /v "$1" /t REG_SZ /d "$2" /f >/dev/null; }

say "Microsoft components: offreg (without it the installer fails with 30117-47)"
M=https://download.microsoft.com/download/41fb59c2-1723-45f9-a270-96b73ad58233/KIT_BUNDLE_WDK_MEDIACREATION/Installers
dl "$M/a3e6d952abf6ea4c57299ff3ea47fac9.cab" offreg64.cab d92cb05a377bdce8f16dec2f9dff3863 \
  && take "$CACHE/offreg64.cab" fil98360233e3e2718ab4ba73c2e80f5954 "$SYS64" offreg.dll || die "could not get the 64-bit offreg.dll"
dl "$M/d2303186aad40bc4d581da29ff1e5074.cab" offreg32.cab ee65c301c12193959b6a839f965e4075 \
  && take "$CACHE/offreg32.cab" fild65dc69c2f134bed2ada78fa942b3548 "$SYS32" offreg.dll || warn "no 32-bit offreg.dll"

say "Microsoft components: msxml6 (without it, error 30088-45 at 66%)"
dl https://download.microsoft.com/download/2/7/7/277681BE-4048-4A58-ABBA-259C465B1699/msxml6-KB2957482-enu-amd64.exe \
  msxml6.exe 7efa46a2a22a00b2df30c84d269caef3 || die "could not get msxml6"
take "$CACHE/msxml6.exe" msxml6.msi "$WORK" msxml6.msi || die "msxml6.msi"
for f in msxml6 msxml6r; do
  take "$WORK/msxml6.msi" "$f.dll.86F857F6_A743_463D_B2FE_98CB5F727E09" "$SYS32" "$f.dll" || warn "32-bit $f"
  take "$WORK/msxml6.msi" "$f.dll.1ECC0691_D2EB_4A33_9CBF_5487E5CB17DB" "$SYS64" "$f.dll" || die "64-bit $f"
done

say "Microsoft components: msls31 and cmd.exe (optional)"
dl https://proxy.usebottles.com/redistributable/dependencies/InstMsiW.exe InstMsiW.exe 53820efbc952107ee1a38be6cd5aa3f0 \
  && take "$CACHE/InstMsiW.exe" msls31.dll "$SYS32" msls31.dll || warn "no msls31"
dl https://am.net/lib/tools/Microsoft/nt/2000/SP4Archive/Q811493_W2K_SP4_X86_EN.exe Q811493.exe e6fc7d6603cbacbcad1ec62d9b6f4018 \
  && take "$CACHE/Q811493.exe" cmd.exe "$SYS32" cmd.exe || warn "no native cmd.exe"

say "Wine settings for the installer"
ovr '*cmd.exe' native,builtin; ovr '*msxml6' native,builtin; ovr msxml6r native,builtin; ovr msls31 native,builtin
ovr '*riched20' native,builtin; ovr t2embed native,builtin; ovr sppc builtin; ovr winscard builtin
W winecfg -v win10 >/dev/null 2>&1 || warn "winecfg -v win10 failed"
W sc create ClickToRunSvc binPath= '"C:\Program Files\Common Files\Microsoft Shared\ClickToRun\OfficeClickToRun.exe" /service' \
  DisplayName= 'Microsoft Office Click-to-Run Service' start= auto type= own error= normal >/dev/null 2>&1 || true

say "Installing Office"
RUN="$C/windows/temp/office-deployment-tool"; mkdir -p "$RUN"
cp -f "$ODT/setup.exe" "$RUN/setup.exe"; cp -f "$ODT/configuration.xml" "$RUN/office-config.xml"
# the progress comes from the installer's own log (UTF-16)
( while sleep 15; do
    l="$(ls -t "$C"/users/*/AppData/Local/Temp/*-????????-????*.log 2>/dev/null | head -n1)"
    [ -n "$l" ] && iconv -f UTF-16LE -t UTF-8 "$l" 2>/dev/null | grep -o 'total progress is now [0-9]*' | tail -n1
  done ) & PROG=$!
( cd "$RUN" && W setup.exe /configure office-config.xml ); rc=$?
kill "$PROG" 2>/dev/null; PROG=""
echo "setup.exe finished (code $rc)"
sleep 5
missing=""; for x in "${@:4}"; do [ -f "$OFFICE16/$x.EXE" ] || missing="$missing $x.EXE"; done
if [ -n "$missing" ]; then
  for l in $(ls -t "$C"/users/*/AppData/Local/Temp/*-????????-????*.log 2>/dev/null | head -n3); do
    iconv -f UTF-16LE -t UTF-8 "$l" | grep -nE 'Task failure|Non Task Error|"Success": false' | head -n10
  done
  die "not created:$missing (30088-45 = msxml6, 30117-47 = offreg)"
fi

say "Final steps"
CTR="$C/Program Files/Common Files/Microsoft Shared/ClickToRun"
for f in AppvIsvSubsystems64.dll C2R64.dll; do
  [ -f "$CTR/$f" ] && install -m 0644 "$CTR/$f" "$OFFICE16/$f" || warn "$f not found in ClickToRun"
done
ovr sppc builtin,native
for p in $(grep -oE 'Product ID="[^"]+"' "$ODT/configuration.xml" | cut -d'"' -f2); do
  W reg add 'HKCU\Software\Microsoft\Office\16.0\Common\Licensing\LicensingNext' /v "$p" /t REG_DWORD /d 2 /f >/dev/null
done
W reg add 'HKCU\Software\Wine\Direct3D' /v MaxVersionGL /t REG_DWORD /d 0x30002 /f >/dev/null
"$RUNNER/bin/wineserver" -k 2>/dev/null; "$RUNNER/bin/wineserver" -w 2>/dev/null
say "Done"
