#!/usr/bin/env python3
"""Removes from user.reg (with Wine stopped) only the keys of Office's experiments."""
import os, re, sys
f = sys.argv[1]
t = open(f, encoding="utf-8", errors="surrogateescape", newline="").read()
parts = re.split(r"(?m)^(?=\[)", t)
unwanted = re.compile(r"\[Software\\\\Microsoft\\\\Office\\\\16\.0\\\\Common\\\\Experiment(Configs|Ecs|Tas)(\\\\[^\]]*)?\]", re.I)
new = "".join(p for p in parts if not unwanted.match(p))
if new != t and t.startswith("WINE REGISTRY"):
    with open(f + ".tmp-office365", "w", encoding="utf-8", errors="surrogateescape", newline="") as s:
        s.write(new)
    os.replace(f + ".tmp-office365", f)
