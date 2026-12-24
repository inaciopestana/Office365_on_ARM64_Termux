#!/usr/bin/env python3
"""Abre o app do Office, guarda um registro leve e reabre se ele cair durante a abertura. uso: vigia.py WINWORD|EXCEL|POWERPNT"""
import glob, os, re, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
H = os.path.expanduser("~")
APP = sys.argv[1]
P, R, PASTA = (os.environ[x] for x in ("O365_PREFIXO", "O365_RUNNER", "O365_PASTA"))
D = H + "/.cache/office365"
N = int(os.environ.get("OFFICE365_TENTATIVA", "1"))
CEDO, LIMITE = float(os.environ.get("OFFICE365_CEDO", "45")), 3


def vivo():
    alvo = ("WINEPREFIX=" + P).encode()
    for d in glob.glob("/proc/[0-9]*"):
        try:
            with open(d + "/cmdline", "rb") as f:
                if (APP + ".EXE").encode() not in f.read().upper():
                    continue
            with open(d + "/environ", "rb") as f:
                if d[6:] != str(os.getpid()) and alvo in f.read().split(b"\0"):
                    return True
        except OSError:
            continue
    return False


os.makedirs(D, exist_ok=True)
for velho in sorted(glob.glob(D + "/abertura-*.log"))[:-8] + sorted(glob.glob(D + "/queda-*"))[:-24]:
    os.remove(velho)
def aquece():
    """Le antes os arquivos que o app carregou da ultima vez: a abertura nao espera o armazenamento."""
    try:
        with open(D + "/arquivos.txt") as f:
            nomes = f.read().splitlines()
    except OSError:
        return

    def le(x):
        try:
            with open(x, "rb", buffering=0) as f:
                while f.read(1 << 22):
                    pass
        except OSError:
            pass
    with ThreadPoolExecutor(6) as e:
        list(e.map(le, nomes))


def anota(texto):
    """Guarda a lista de arquivos desta abertura para a proxima."""
    dlls = {x.split("\\")[-1].lower() for x in re.findall(r'Loaded L"([^"]+)"', texto)}
    if len(dlls) < 150:
        return
    achados = {}
    for raiz in (P + "/drive_c/Program Files/Microsoft Office/root", R + "/lib/wine/aarch64-windows", R + "/lib/wine/aarch64-unix"):
        for d, _, ns in os.walk(raiz):
            for n in ns:
                b = n.lower()
                if b in dlls or b[:-3] + ".dll" in dlls and b.endswith(".so"):
                    achados[os.path.join(d, n)] = 1
    with open(D + "/arquivos.novo", "w") as f:
        f.write("\n".join(achados) + "\n")
    os.replace(D + "/arquivos.novo", D + "/arquivos.txt")


def guarda_uls(destino):
    """O registro do proprio Office some depois de algumas aberturas: copia o desta queda."""
    fs = [x for x in glob.glob(P + "/drive_c/users/*/AppData/Local/Temp/Diagnostics/*/*.log") if os.path.getmtime(x) >= t]
    with open(destino, "wb") as s:
        for x in sorted(fs, key=os.path.getmtime):
            with open(x, "rb") as f:
                s.write(f.read().rstrip(b"\0") + b"\n")


if os.environ.get("OFFICE365_SEM_AQUECER") != "1":
    aquece()
log = D + time.strftime("/abertura-%Y%m%d-%H%M%S.log")
env = dict(os.environ)
env.setdefault("WINEDEBUG", "err+all,fixme-all,+loaddll")
t = time.time()
try:
    with open(log, "w") as f:
        rc = subprocess.call(["bash", PASTA + "/lancador/lancar.sh", APP], env=env, stdin=subprocess.DEVNULL, stdout=f, stderr=f)
except KeyboardInterrupt:
    sys.exit(130)
durou = time.time() - t
with open(log, errors="replace") as f:
    texto = f.read()
if re.search(r"\[erro\]", texto):
    sys.exit(re.search(r"\[erro\].*", texto)[0])
mandado = os.path.exists(D + "/encerrando")  # o teste fechou de proposito
caiu = not mandado and durou < CEDO and not vivo() and (rc != 0 or durou < 12 or re.search(r"Unhandled exception code|ecdbg crash", texto))
# protecao (version.dll): guarda as quedas evitadas
evitadas = len(re.findall(r"protecao2108: reparo #", texto))
if evitadas:
    with open(D + time.strftime("/reparo-%Y%m%d-%H%M%S.txt"), "w") as f:
        f.write("\n".join(l for l in texto.splitlines() if "protecao2108" in l or "loaddll:build_module" in l) + "\n")
    print("a protecao evitou %d queda(s) nesta abertura" % evitadas, flush=True)
if not caiu:
    anota(texto)
    if not mandado:   # fontes na nuvem: uma vez so, em segundo plano (office365.py, fontes_auto)
        with open(D + "/fontes.log", "a") as f:
            subprocess.Popen([sys.executable, PASTA + "/office365.py", "fontes", "auto"], stdin=subprocess.DEVNULL, stdout=f, stderr=f, start_new_session=True)
    sys.exit(rc)
queda = log.replace("/abertura-", "/queda-")
with open(log, "a") as f:
    f.write("\n##### queda na abertura: tentativa %d, codigo %s, durou %.0f s\n" % (N, rc, durou))
os.replace(log, queda)
guarda_uls(queda[:-4] + "-office.txt")
if N >= LIMITE:
    sys.exit("o %s caiu ao abrir %d vezes seguidas; registro em %s" % (APP, N, D))
print("o %s caiu ao abrir (codigo %s, %.0f s); abrindo de novo..." % (APP, rc, durou), flush=True)
os.environ["OFFICE365_TENTATIVA"] = str(N + 1)
os.execvp("bash", ["bash", PASTA + "/lancador/iniciar.sh", APP])
