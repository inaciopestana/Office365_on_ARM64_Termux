import re, sys
f, t0, t1 = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]); S = {}; T = []; main = None
for l in open(f, errors="replace"):
    a = l.split()
    if not a: continue
    if a[0] == "S": S[int(a[1])] = a[2:]
    elif a[0] == "T": T.append((int(a[1]) / 1000, a[2], int(a[3]), int(a[4])))
    elif a[0] in ("START", "END", "MAIN", "E"): print(l.strip())
    if a[0] == "MAIN": main = a[1]
for t, th, s, c in T:
    if t0 <= t <= t1 and (len(sys.argv) < 5 or th == sys.argv[4]): print("%7.2f %s cpu %d  %s" % (t, th + ("*" if th == main else ""), c, " < ".join(S.get(s, ["-"])[:14])))
