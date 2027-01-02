#!/usr/bin/env python3
"""folders.py LOG OUT    which folders a program lists and opens while it starts, from Wine's messages about files (WINEDEBUG=+file,+timestamp).
Only folders of Windows, of Office and its fonts keep their names: everything else becomes <other>, and no name of a file is written."""
import re, sys
LOG, OUT = sys.argv[1:3]
KEEP = ("c:\\windows", "c:\\program files", "c:\\programdata", "c:\\users\\*\\appdata\\local\\microsoft\\fontcache", "c:\\users\\*\\appdata\\local\\microsoft\\office",
        "c:\\users\\*\\appdata\\local\\microsoft\\windows\\fonts", "c:\\users\\*\\appdata\\roaming\\microsoft\\templates", "c:\\users\\*\\appdata\\roaming\\microsoft\\word",
        "c:\\users\\*\\appdata\\roaming\\microsoft\\uproof", "c:\\users\\*\\appdata\\roaming\\microsoft\\addins")


def mask(p):
    p = p.lower().rstrip("\\")
    p = re.sub(r"^\\\?\?\\", "", p)
    p = re.sub(r"^c:\\users\\[^\\]+", r"c:\\users\\*", p)
    for k in KEEP:
        if p == k or p.startswith(k + "\\") or k == "c:\\program files" and p.startswith("c:\\program files"):
            a = [("<name>" if "@" in x or re.search(r"[0-9a-f]{8}", x) and not re.fullmatch(r"[0-9]{1,5}", x) else x) for x in p.split("\\")]
            return "\\".join(a[:9])
    return "\\".join(p.split("\\")[:5]) + "\\<other>" if p.startswith("c:\\users\\*\\appdata") else "<other>"


line = re.compile(r"(\d+\.\d+):([0-9a-f]{4}):trace:file:(\w+) (.*)")
ev, count = [], {}
with open(LOG, errors="replace") as f:
    for l in f:
        m = line.match(l)
        if m:
            ev.append((float(m[1]), m[2], m[3], m[4]))
            count[m[2]] = count.get(m[2], 0) + 1
busy = sorted(count, key=lambda x: -count[x])[:4]
with open(OUT, "w") as o:
    o.write("threads %s\n" % " ".join("%s:%d" % (x, count[x]) for x in busy))
    for th in busy[:2]:
        e = [x for x in ev if x[1] == th]
        o.write("\n== thread %s, %d calls, from %.3f to %.3f\n" % (th, len(e), e[0][0], e[-1][0]))
        D, now, line_, q_ = {}, None, [], None
        for i, (t, _, fn, r) in enumerate(e):
            dt = min(e[i + 1][0] - t, 0.5) if i + 1 < len(e) else 0
            n = re.search(r'name=L"(.*?)" objattr', r)
            if n and fn in ("NtCreateFile", "NtOpenFile"):
                p = n[1].replace("\\\\", "\\")
                isdir = re.search(r"options=[0-9a-f]*[13579bdf]\b", r)
                now = mask(p if isdir else p.rpartition("\\")[0])
                k = ("list " if isdir else "open ") + now
            elif fn == "NtQueryDirectoryFile":
                q = re.search(r' (L".*?"|\(null\)|L"") 0x', r)
                w = (q[1] if q else "")
                w = "(next)" if "<null>" in r or w == "(null)" else "(all)" if w in ('L""', 'L"*"') else "*" + w[-5:-1].lower() if "*" in w else "(one name)"
                k = "query %s %s" % (now or "?", w)
                q_ = k
            elif fn in ("append_entry", "init_cached_dir_data", "read_directory_data") and q_:      # names read from the storage: the time is of the question
                k = q_
                D[k][1] += dt
                D[k][3] += fn == "append_entry"
                continue
            else:
                k = "other " + fn
            a = D.setdefault(k, [0, 0.0, t, 0])
            a[0] += 1
            a[1] += dt
            if not line_ or line_[-1][1] != k:
                line_.append([t, k, 1])
            else:
                line_[-1][2] += 1
        o.write("time until the next call, by folder\n")
        for k, (n, s, t, names) in sorted(D.items(), key=lambda q: -q[1][1])[:70]:
            o.write("%8.3f s %6d x %7d names  first at %.3f  %s\n" % (s, n, names, t - e[0][0], k))
        o.write("in order\n")
        for t, k, n in line_[:6000]:
            if not k.startswith("other"):
                o.write("%.3f %d %s\n" % (t - e[0][0], n, k))
