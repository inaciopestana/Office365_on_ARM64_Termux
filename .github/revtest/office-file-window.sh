#!/usr/bin/env bash
# Tries the window of Ubuntu for "Open" and "Save As" of Office, in the place of the one of Wine. Run it in the terminal of Ubuntu, with Office closed.
#   bash office-file-window.sh install   puts it in the Soda that you use now (the files from before are kept)
#   bash office-file-window.sh report    how it went, in a text file without names of files
#   bash office-file-window.sh back      everything as it was before
set -uo pipefail
PACK="$(cd "$(dirname "$0")" && pwd)/office-file-window.tar.xz"
SHA=@SHA256@
CFG="$HOME/.config/office365"; ENVF="$CFG/environment.sh"; CACHE="$HOME/.cache/office365"; LOG="$CACHE/file-window.log"
stop() { echo "[stop] $*"; exit 1; }
[ "$(id -u)" != 0 ] || stop "run it as your own user, not as root"
[ -f "$ENVF" ] || stop "Office 365 was not found ($ENVF)"
# shellcheck disable=SC1090
. "$ENVF"; R="${O365_RUNNER:?}"; PFX="${O365_PREFIX:?}"; DIR="${O365_DIR:?}"
T="$DIR/test-file-window"; KEEP="$DIR/before-file-window"; BEGIN="$DIR/launcher/begin.sh"
DLLS="aarch64-windows/comdlg32.dll i386-windows/comdlg32.dll aarch64-unix/comdlg32.so"

office_open() {
  local p
  for p in $(pgrep -f '(WINWORD|EXCEL|POWERPNT|OUTLOOK|ONENOTE|MSACCESS|MSPUB)\.EXE'); do
    { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -xF "WINEPREFIX=$PFX" > /dev/null && return 0
  done; return 1
}
others_open() { # programs opened with the command 'wine' use the same Soda, with a folder of their own
  local p x
  for p in $(pgrep -f 'wineserver|\.exe'); do
    x="$(readlink "/proc/$p/exe" 2>/dev/null) $({ tr '\0' ' ' < "/proc/$p/cmdline"; } 2>/dev/null)"
    case "$x" in *"$R/"*) { tr '\0' '\n' < "/proc/$p/environ"; } 2>/dev/null | grep -E '^WINEPREFIX=' | grep -vxF "WINEPREFIX=$PFX" > /dev/null && return 0 ;; esac
  done; return 1
}
closed() {
  ! office_open || stop "save and close Word, Excel and PowerPoint first, then run this again. Nothing changed"
  ! others_open || stop "close the other Windows programs that you opened with the command 'wine', then run this again. Nothing changed"
  echo "[10%] closing the Windows services of Office (up to 1 minute)"
  WINEPREFIX="$PFX" timeout 30 "$R/bin/wineserver" -k 2>/dev/null; WINEPREFIX="$PFX" timeout 30 "$R/bin/wineserver" -w 2>/dev/null; true
}

case "${1:-}" in
install)
  case "$(basename "$R")" in *5455137*) ;; *) stop "this test is for the Soda r8, and Office opens with $(basename "$R")" ;; esac
  [ -d "$R/lib/wine/aarch64-unix" ] || stop "the folder of Soda is not as expected: $R"
  [ ! -e "$KEEP" ] || stop "it is already installed. To go back: bash $0 back"
  [ -f "$PACK" ] || stop "office-file-window.tar.xz must be in the same folder as this script"
  echo "$SHA  $PACK" | sha256sum --quiet -c - 2>/dev/null || stop "office-file-window.tar.xz is not complete; download it again"
  closed
  W="$(mktemp -d "$DIR/new-file-window.XXXXXX")" || stop "no space in $DIR"; trap 'rm -rf "${W:?}"' EXIT
  echo "[30%] opening the package"
  tar -xJf "$PACK" -C "$W" || stop "could not open the package. Nothing changed"
  LC_ALL="${O365_LOCALE:-}" ldd "$W/program/file-dialog" 2>&1 | grep -q 'not found' && stop "a library is missing in Ubuntu: $(ldd "$W/program/file-dialog" 2>&1 | grep 'not found' | head -n 3). Nothing changed"
  if [ "${O365_LANGUAGE#*:}" = pt ] && [ ! -e /usr/share/locale-langpack/pt_BR/LC_MESSAGES/gtk30.mo ]; then
    echo "[40%] installing the Portuguese texts of that window (package language-pack-gnome-pt, 7 MB)"
    { sudo apt-get update -qq && sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends language-pack-gnome-pt; } > "$CACHE/file-window-apt.log" 2>&1 \
      || echo "      it was not possible now: part of the window will be in English. The test goes on"
  fi
  echo "[70%] keeping the files from before"
  mkdir -p "$KEEP.new"
  for f in $DLLS; do [ ! -e "$R/lib/wine/$f" ] || { mkdir -p "$KEEP.new/$(dirname "$f")"; cp -p "$R/lib/wine/$f" "$KEEP.new/$f" || stop "could not keep $f. Nothing changed"; }; done
  cp -p "$BEGIN" "$KEEP.new/begin.sh" || stop "could not keep begin.sh. Nothing changed"
  echo "$R" > "$KEEP.new/runner"; mv "$KEEP.new" "$KEEP"
  echo "[80%] putting the new ones"
  [ ! -e "$T" ] || mv "$T" "$T.$(date +%s)"
  mv "$W/program" "$T"; chmod 755 "$T"/*
  for f in $DLLS; do cp "$W/wine/$f" "$R/lib/wine/$f.new" && chmod 755 "$R/lib/wine/$f.new" && mv -f "$R/lib/wine/$f.new" "$R/lib/wine/$f" || stop "could not write $f. Run: bash $0 back"; done
  python3 -I - "$BEGIN" "$T/start" <<'P' || stop "could not change begin.sh. Run: bash office-file-window.sh back"
import os, re, shlex, sys
path, start = sys.argv[1:]
text = open(path, encoding="utf-8").read()
text, n = re.subn(r"(?m)^(APP=.*)$", lambda m: m.group(1) + "\nexport WINE_FILE_DIALOG=" + shlex.quote(start) + "      # test of the file window", text, count=1)
assert n == 1
with open(path + ".new", "w", encoding="utf-8") as f: f.write(text)
os.chmod(path + ".new", os.stat(path).st_mode & 0o777); os.replace(path + ".new", path)
P
  mkdir -p "$CACHE"; : > "$LOG"
  echo "[100%] done. Open Word and use File > Open > Browse, and Save As > Browse."
  echo; echo "  After trying:   bash $0 report"; echo "  To go back:     bash $0 back" ;;
back)
  [ -d "$KEEP" ] || stop "there is nothing to go back to: it is not installed"
  R="$(cat "$KEEP/runner")"; closed
  for f in $DLLS; do
    if [ -e "$KEEP/$f" ]; then cp -p "$KEEP/$f" "$R/lib/wine/$f.new" && mv -f "$R/lib/wine/$f.new" "$R/lib/wine/$f" || stop "could not write $f; run it again"
    elif [ -e "$R/lib/wine/$f" ]; then mkdir -p "$T/used/$(dirname "$f")"; mv "$R/lib/wine/$f" "$T/used/$f"; fi
  done
  cp -p "$KEEP/begin.sh" "$BEGIN.new" && mv -f "$BEGIN.new" "$BEGIN" || stop "could not write begin.sh; run it again"
  mv "$KEEP" "$KEEP.done.$(date +%s)"
  echo "[100%] done: Office opens and saves with the window of Wine again. Nothing of yours was deleted." ;;
report)
  OUT=/mnt/sdcard/Download/office-file-window.txt; { : > "$OUT"; } 2>/dev/null || OUT="$HOME/office-file-window.txt"
  { echo "file window $(date '+%F %H:%M')  soda $(basename "$R")  installed: $([ -d "$KEEP" ] && echo "yes, $(date -r "$KEEP" '+%F %H:%M')" || echo no)"
    for f in $DLLS; do printf '%-34s %s\n' "$f" "$(sha256sum "$R/lib/wine/$f" 2>/dev/null | cut -c1-16)"; done
    echo "line in begin.sh: $(grep -c 'test of the file window' "$BEGIN")   gtk texts: $(ls /usr/share/locale-langpack/pt_BR/LC_MESSAGES/gtk30.mo >/dev/null 2>&1 && echo yes || echo no)   bwrap: $(command -v bwrap >/dev/null && echo yes || echo no)"
    t0=$(date +%s%N); "$T/onedrive-folder" cloud > /dev/null 2>&1; echo "OneDrive by its address in the cloud: $([ $? = 0 ] && echo yes || echo no) ($((($(date +%s%N) - t0) / 1000000)) ms)"
    [ ! -d "$KEEP" ] || echo "since then: $(find "$CACHE" -maxdepth 1 -name 'opening-*.log' -newer "$KEEP/runner" 2>/dev/null | wc -l) openings, $(find "$CACHE" -maxdepth 1 -name 'crash-*.log' -newer "$KEEP/runner" 2>/dev/null | wc -l) crashes while opening"
    echo "-- windows shown: seconds from the click to the program, to the answer about the folder and to the first image; then what happened"
    python3 -I - "$LOG" <<'P'
import collections, sys
seen = collections.OrderedDict()
try: lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
except OSError: lines = []
for l in lines:
    p = l.split(" ", 3)
    if len(p) > 3 or (len(p) == 3 and p[2] == "click"): seen.setdefault(p[0], []).append((float(p[1]), " ".join(p[2:])))
for pid, e in list(seen.items())[-40:]:
    t0 = e[0][0]; at = {}
    for t, w in e: at.setdefault(w, t - t0)
    f = lambda w: "%.2f" % at[w] if w in at else "-"
    skip = ("click", "window: started", "window: ready", "window: drawn", "program: done", "program: filter", "program: mode", "program: parent", "program: controls", "program: show", "program: type", "program: name", "program: ext", "program: multiple", "window: name")
    print("%s / %s / %s   %s  (%.0f s)" % (f("window: started"), f("window: ready"), f("window: drawn"), ", ".join(w.replace("window: ", "").replace("program: ", ">") for t, w in e if w not in skip), e[-1][0] - t0))
P
    echo "-- messages of the window"; sort "$CACHE/file-window-errors.log" 2>/dev/null | sed -E "s#$HOME#~#g; s#/[^ ]*/##g; s/[0-9:.]{8,}//g; s/\([^)]*\)//" | sort | uniq -c | sort -rn | head -n 12 | cut -c1-200
  } | tee "$OUT"
  echo; echo "Saved in $OUT" ;;
*) echo "use: bash $0 install|report|back" ;;
esac
