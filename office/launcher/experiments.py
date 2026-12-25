#!/usr/bin/env python3
"""Forgets the lists of experiments that Office downloads (one of them turns the animations off).

experiments.py USER.REG        with Wine stopped: removes the lists of every app from the file
experiments.py USER.REG APP    with Wine running: prints a .reg file that removes the lists of this app only
"""
import os, re, sys
f = sys.argv[1]
t = open(f, encoding="utf-8", errors="surrogateescape", newline="").read()
KEY = r"Software\\\\Microsoft\\\\Office\\\\16\.0\\\\Common\\\\Experiment(?:Configs|Ecs|Tas)?"
if len(sys.argv) > 2:
    name = {"winword": "word", "powerpnt": "powerpoint"}.get(sys.argv[2].lower(), sys.argv[2].lower())
    found = re.findall(r"(?mi)^\[(%s(?:\\\\[^\\\]]+)*?\\\\%s)(?:\\\\[^\]]*)?\]" % (KEY, re.escape(name)), t)
    if found:
        print("Windows Registry Editor Version 5.00\r\n")
        for k in sorted({k.replace("\\\\", "\\") for k in found}):
            print("[-HKEY_CURRENT_USER\\%s]\r" % k)
    sys.exit()
parts = re.split(r"(?m)^(?=\[)", t)
unwanted = re.compile(r"\[%s(?<!Experiment)(\\\\[^\]]*)?\]" % KEY, re.I)
new = "".join(p for p in parts if not unwanted.match(p))
if new != t and t.startswith("WINE REGISTRY"):
    with open(f + ".tmp-office365", "w", encoding="utf-8", errors="surrogateescape", newline="") as s:
        s.write(new)
    os.replace(f + ".tmp-office365", f)
