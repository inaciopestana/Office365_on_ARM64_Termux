# keys.sh <name> <options...>: opens scrcpy, presses keys and shows what the phone received
N=$1; shift; : > keys.log; : > server.log; ../b/app/scrcpy -s 10.0.0.9:5555 --no-audio --hwdec=disabled --window-title=DeX "$@" > out-$N.txt 2>&1 & P=$!
for i in $(seq 30); do W=$(xdotool search --onlyvisible --name '^DeX$' 2>/dev/null | tail -1); [ -n "$W" ] && break; sleep 0.3; done; sleep 2; xdotool windowfocus $W; sleep 0.7
st() { echo "   window: $(xprop -id $W _NET_WM_STATE | sed 's/.*= //'), active: $(xdotool getactivewindow getwindowname 2>/dev/null)"; }
press() { : > keys.log; xdotool key --clearmodifiers "$@"; sleep 0.45; echo "  $* -> $(paste -sd, keys.log | sed 's/,/, /g')"; }
echo "=== $N"; st
