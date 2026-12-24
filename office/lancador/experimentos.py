#!/usr/bin/env python3
"""Tira do user.reg (com o Wine parado) so as chaves de experimentos do Office."""
import os, re, sys
f = sys.argv[1]
t = open(f, encoding="utf-8", errors="surrogateescape", newline="").read()
partes = re.split(r"(?m)^(?=\[)", t)
ruim = re.compile(r"\[Software\\\\Microsoft\\\\Office\\\\16\.0\\\\Common\\\\Experiment(Configs|Ecs|Tas)(\\\\[^\]]*)?\]", re.I)
novo = "".join(p for p in partes if not ruim.match(p))
if novo != t and t.startswith("WINE REGISTRY"):
    with open(f + ".tmp2108", "w", encoding="utf-8", errors="surrogateescape", newline="") as s:
        s.write(novo)
    os.replace(f + ".tmp2108", f)
