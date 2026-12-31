#!/bin/bash
# Opens the RStudio that is already installed with the correction for "write EFAULT", to see whether it works on this tablet.
# Nothing is installed or changed: the correction stays in a temporary folder. Run in a terminal of the desktop:  bash rstudio-test.sh
set -u
OUT=/mnt/sdcard/Download/rstudio-test.txt
[ -d /mnt/sdcard/Download ] && : 2>/dev/null > "$OUT" || OUT=$HOME/rstudio-test.txt
say() { echo "$*" | tee -a "$OUT"; }
[ "$(id -u)" != 0 ] || { echo "Run it as your user, in a terminal of the desktop."; exit 1; }
[ -n "${DISPLAY:-}" ] || { echo "Run it in a terminal of the desktop."; exit 1; }
[ -x /usr/lib/rstudio/rstudio ] || { echo "RStudio is not installed."; exit 1; }
if pgrep -u "$(id -u)" -x rstudio >/dev/null; then echo "RStudio is open. Save your work, close it and run this again."; exit 1; fi
T=$(mktemp -d "${TMPDIR:-/tmp}/rstudio-test.XXXXXX") || exit 1
base64 -d <<'EOF' | gunzip > "$T/electron-empty-write.so"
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
dWhdvl7080LoUsflY21c+HPiOozbARPpyUu3yQffIse3iqSH5qUEcl0Iv8Xz4Z5sgzEKuiwwRhbDGFnUMSpVxyhfHSMH1BOT4HkKjAvt/7pU+jwhpWs65FiB
3xJwr690ptreObBNOF6V2vvoGnr3gPjyzOSddmnqcD78XrWYmx/Vx2nbY+pZA2fFpDn0eUOi82KrEH1M3occUl//Db8NaOw0vs/gu+2mfo5oz/D053ePsOd3
y5Y4Vqx8fNlT9iWaPq/R2+Ca5/PUrp3nafIQ8gh7mTcP3tY01Hkc84uKHI0er8tT77c2OtcT7dUKUd/sqM9TGdHIiNHXLfrzVv6ti1oPXrzQ96HaqxeivXoh
xncx3MsYzk9Y1d/MjL6aEaZKf0Hfxc+kz04vK8ph+G7+o6Isgcffi0DuBFkN8ncgd4MshIdgx0D6QQ6D7AVZOKgo6fA8dBXIVSBbQB4CeRjkEMiLIJfAw+qc
K4qyG2QFyMsgm0Da4GF1B8g2kP0gvwKZ8yeYTBBHBUj63qUF5GaQ/SAPgbwIsgjiqb2qKG6Qx0DCQz1SOKQoIyBfA1lB4wPZBnL1NUUJ0rhB3g/xFF5XlCYa
J8hfg+z4VlGyIZ5jw+AP5GUZ8kDjvQn9gngWjyhKFcjqkKL00DhBmlIi/x+C8KOVxNQ0XZianqty9PXqEeh3Effahr7z7QduMeMK2P/7MEG/V1DCPteeYdln
2i+Vtoo/OPflyQxgWN1qWh/s9Gf1fvhspu8bfg85p68q7BlV+9L3pz2e0Z3Xmtp218/Mb6T4UjOqys59efrMyVPgKa3070z2PdLyXcllu5O+v1f8yy9+kHq2
tL/0M/vn9gi7x8/2f/a5fVeyfXeSXa1i3yvaz/Z/YQdLNZYh+hAV+rGdxUJfAZthXI7A/ClU+5GRuU/cL5Sf+1J9lE+5QvrYHOJfpZXb9pn3pyxpTV6aqnUz
7QlVar7o2LfH8eWn7+LA1+pIX+XRfLWD7fY4vuDZLCkAX+4Yvp7kfF0G2+o4vtJhHBaP0dcisF0Wxxcd09Vj9LUdbIvi+DoE5f4x+uoD2+w4vgahvG2MuZ9G
1+Cl2L4WS9raH4sv+v+UfhfDF11XLVB+BHyp7/3tGUX7kvcnlY27195qapOW/EzcDD5PnzwFi9Oepvo7TO3j+OuH8tf+NHZ/ZthHfh7DH90DCqF8NexTBdH9
vSG8nKqtQM2l6nM11GmK43MzlN8/9N18dkOdyjg+++h7zmvfzacJ9sqiOD4LoPzUd/S5CuqkxxmfJij/J9i/G7m5U9qa3Jb0fTp71H1sufZF89dB9/Xfx47x
GJT/O/grjhJjGY3xpcgYEQgEAoFAIBAIBAKBQCAQCAQCgUAgEAgEAoFAIBAIBAKBQCAQCAQCgUAgEAgEAoFAIBAIBAKBQCAQCAQCgUAgEAgEAoFAIBAIBAKB
QCAQCAQCgUAgEAgEAoFAIBAIBAKBQCAQCAQCgUAgEAgEAoFAIBAIBAKBQCAQCAQCgUAgEAgEAoFAIBAIBAKBQCAQCAQCgUAgEAgEAoFAIBAIBAKBQCAQCAQC
gUAgEAgEAoFAIBAIBAKBQCAQCMTY0ZilSds4TbaP12QfkyRTE0VMVjG5k8leJgeZtNytyRVMNjPZzWSQycwJrF0mG5m0sHgE1vyjQqRezr6kMz2YpkkWPjmU
q8l7mN4+olWYyvSdTE5hsiiklU9jupnJa7eUBtWetZfE+F72JVlPoKiJVKb6mD0Li+QwKTFZqAh8NdLN7LOZnsLkZD2+1Ei+PyUyzlXM0V2G9qYb+nNT0fqj
5/EW01uYP4XpelyDTC9m5TLTs/+/J2j6nSUXhYTv2AEto+VlZY9YCp9ds6Hev8Ey/wHrA9aiuQs3qOqClxcUW4uKrQtmswJCrL5qn9/rd64h1nX1G6zVTl81
sbpfrPe9WKdJv1cr2ejx+moa6iMUB5R5PbVOasi+Ndb6ibWmvgb++j1N8HctKFDW4Hb6ncTqqXas9TrrPI5qtzesaTUcTq/X+aJWQ/8Ojp11NS5otQF8aT7W
+HzE6mqoq/PU+2/DsNP1cx3mnD4f9XWoy9rI5Tc6z3VMZD5EwzrVZa8UXpcSV19fP/cyXjSse136DNPAOCvuY2tKr6+vI12uiB7WqFzA1qiu6+u0xVBfj9HY
fzt8TJw/fd/Qpb5vGPOn9/9JVr/UsA/pUt+3aP0JUeo/y3KSbNindZljiNdk0FcY6hvXoc2Q8ExD/ecM9fXzTZfuCfHrOw319XNFl9kJ4l/H6i9g+uHcSBk0
2JsN86iBfdfHZ7clUi4W4rf/kqF+f16kHEmK3r6OV+GTwZ1b+jnaPhJ5jhrr67IVPuO5+vo5WxSK3p6x/pss93p9fd9dxOoPCpHnqtkwjh2s/8Zzt1BheUjQ
/juG+uFMCnHj1/ELxoXjE5nU6rckqH+YtVT0Z3Za/bkk+v7DSynKvvogs/iQxN+//gdm0fU5uAYBAA==
EOF
echo "a647d5d7b1193d50088bb0ea86356d8316a8215f9a14d234d8bfeb9098b83560  $T/electron-empty-write.so" | sha256sum -c --quiet || { echo "The file came incomplete; download it again."; exit 1; }
chmod 644 "$T/electron-empty-write.so"; L=$T/electron-empty-write.so
say "RStudio $(dpkg-query -W -f='${Version}' rstudio 2>/dev/null), kernel $(uname -r | cut -d- -f1), $(date '+%Y-%m-%d %H:%M')"
echo "[1/3] what this kernel says about an empty write from the address that Electron uses"
cat > "$T/w.py" <<'EOF'
import ctypes, os
c = ctypes.CDLL(None, use_errno=True); r, w = os.pipe()
n = c.write(w, ctypes.c_void_p((1 << 40) - 1), ctypes.c_size_t(0))
print("accepted" if n == 0 else "refused (%s)" % os.strerror(ctypes.get_errno()))
EOF
say "  without the correction: $(python3 -I "$T/w.py")"
say "  with the correction:    $(LD_PRELOAD=$L python3 -I "$T/w.py")"
echo "[2/3] opening RStudio with the correction"
# env right before RStudio: the correction leaves any other program, setsid too
setsid env LD_PRELOAD="$L" /usr/lib/rstudio/rstudio --no-sandbox > "$T/rstudio.log" 2>&1 < /dev/null &
P=$!
for i in $(seq 0 5 100); do printf '\r  %3d%%' "$i"; sleep 2; done; echo
echo "[3/3] result"
RUN=NO FIX=NO SES=NO ERR=0
kill -0 "$P" 2>/dev/null && RUN=yes
grep -q electron-empty-write "/proc/$P/maps" 2>/dev/null && FIX=yes
pgrep -u "$(id -u)" -x rsession >/dev/null && SES=yes
command -v xwininfo >/dev/null && ERR=$(xwininfo -root -tree 2>/dev/null | grep -icE '"Error".*rstudio')
say "  RStudio running: $RUN   correction loaded: $FIX   R session: $SES   error windows: $ERR"
if [ "$RUN$FIX$SES$ERR" = yesyesyes0 ]; then say "  RESULT: OK"; else say "  RESULT: NOT OK"; fi
say "  messages, without the harmless ones:"
grep -v -e glXGetMscRateOML -e XFree86-VidModeExtension -e /run/dbus/system_bus_socket -e 'Glycin running without sandbox' "$T/rstudio.log" | sort | uniq -c | sort -rn | head -n 15 | cut -c1-220 | tee -a "$OUT"
[ "$RUN" = NO ] || echo; [ "$RUN" = NO ] || echo "RStudio stays open: use it a little (type 1+1 in the console, make a plot, open a file)."
echo "The report is in $OUT"
