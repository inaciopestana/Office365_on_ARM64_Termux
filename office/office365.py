#!/usr/bin/env python3
"""Microsoft 365 (Word, Excel e PowerPoint 2108) no Ubuntu ARM64, com o Soda modificado. Rode como o usuario do desktop, sem sudo.

  office365 instalar            faz tudo, em etapas; se parar no meio, rode de novo que continua
  office365 word|excel|powerpoint [arquivos]
  office365 conta               entra na conta Microsoft (abre o Chrome) e testa
  office365 ver                 mostra o que esta instalado e o que falta
  office365 ajustar             refaz so os ajustes, sem reinstalar o Office
  office365 fontes ver|windows|tudo      baixa de uma vez as fontes na nuvem do Office
  office365 parar               encerra o Office, o Wine e a ponte de login deste prefixo
  office365 composicao 2108|nova         qual windows.ui o Office usa (padrao 2108)
  office365 registro liga|desliga        registro detalhado do Office, para diagnostico

Opcoes do instalar:
  --idioma pt-BR        idioma do Office (padrao pt-BR; ex.: en-US, es-ES)
  --dpi 144             escala do Office (96 = 100%%, 144 = 150%%)
  --odt ARQUIVO         setup.exe ou officedeploymenttool_*.exe ja baixado
  --runner PASTA|ZIP    runner ja instalado, ou o soda-office365-arm64.zip ja baixado
  --prefixo PASTA       pasta do Wine (padrao ~/.wine-office365)
  --sem-conta --sem-menu --sem-padrao    pula essas etapas
  --fontes tudo         fontes na nuvem do Office, baixadas sozinhas quando o primeiro app for fechado: tudo (padrao), windows ou nao
  --aceito-termos       voce ja leu e aceita os termos da Microsoft (sem isso, o instalador pergunta)
Nenhuma senha, ticket ou e-mail aparece na tela. Precisa de uma assinatura do Microsoft 365 sua."""
import argparse, glob, hashlib, json, os, re, shutil, struct, subprocess, sys, tempfile, threading, time, urllib.request, zipfile, zlib

H = os.path.expanduser("~")
AQUI = os.path.dirname(os.path.realpath(__file__))
PASTA = H + "/.local/share/office365"
CONF, AMB = H + "/.config/office365/config.json", H + "/.config/office365/ambiente.sh"
CACHE = H + "/.cache/office365"
CHROME = H + "/.local/bin/chrome-certo"
DADOS = os.environ.get("XDG_DATA_HOME") or H + "/.local/share"
CONFIG = os.environ.get("XDG_CONFIG_HOME") or H + "/.config"
VERSAO_OFFICE = "16.0.14326.20348"
PAGINA_ODT = "https://www.microsoft.com/en-us/download/details.aspx?id=49117"
CDN_ODT = "https://officecdn.microsoft.com/pr/wsus/setup.exe"  # setup.exe do ODT, atual
ODT_USADO = "50facf295f357d8230b4d50678536148e32f34b4ac33387269d5a72c93ff810a"  # setup.exe usado no tablet do autor
APPS = (("word", "Word", "WINWORD", "wordicon.exe", "Criar e editar documentos"),
        ("excel", "Excel", "EXCEL", "xlicons.exe", "Criar e editar planilhas"),
        ("powerpoint", "PowerPoint", "POWERPNT", "pptico.exe", "Criar e editar apresentações"))
OOX = "application/vnd.openxmlformats-officedocument."
TIPOS = {"word": (["application/msword", OOX + "wordprocessingml.document"],
                  ["application/rtf", "text/rtf", "application/msword-template", OOX + "wordprocessingml.template", "application/vnd.ms-word.document.macroenabled.12"]),
         "excel": (["application/vnd.ms-excel", OOX + "spreadsheetml.sheet"],
                   ["text/csv", OOX + "spreadsheetml.template", "application/vnd.ms-excel.sheet.macroenabled.12", "application/vnd.ms-excel.sheet.binary.macroenabled.12"]),
         "powerpoint": (["application/vnd.ms-powerpoint", OOX + "presentationml.presentation"],
                        [OOX + "presentationml.slideshow", OOX + "presentationml.template", "application/vnd.ms-powerpoint.presentation.macroenabled.12"])}
# classes da windows.ui.dll que o Office usa pela ativacao do Windows Runtime
CLASSES_UI = ["Windows.UI.Composition." + x for x in (
    "CompositionEffectSourceParameter", "CompositionPath", "Compositor", "Core.CompositorController", "Interactions.CompositionConditionalValue",
    "Interactions.InteractionTracker", "Interactions.InteractionTrackerInertiaRestingValue", "Interactions.VisualInteractionSource")] + [
    "Windows.UI.ViewManagement." + x for x in ("AccessibilitySettings", "InputPane", "UISettings", "UIViewSettings")]
WXPNSE = "{12F0008F-2113-482A-80B3-FD5E91C12313}"
FONTE, NOME_FONTE = "simbolos-office-arm64.ttf", "Simbolos Office ARM64"
GECKO = ("wine-gecko-2.47.4-x86_64.msi", "https://dl.winehq.org/wine/wine-gecko/2.47.4/", "e590b7d988a32d6aa4cf1d8aa3aa3d33766fdd4cf4c89c2dcc2095ecb28d066f")
COMUM = r"Software\Microsoft\Office\16.0\Common"
PRINCIPAL = "service::ssl.live.com::MBI_SSL"
ESCOPOS = (PRINCIPAL, "service::officeapps.live.com::MBI_SSL_SHORT", "service::ssl.live.com::MBI_SSL_SHORT")
C = {}
RES = []


# ------------------------------------------------------------------ basico
def diz(t):
    print(t, flush=True)


def fim(t):
    diz(t)
    sys.exit(1)


def nota(nome, certo, extra="", obrigatorio=True):
    RES.append((nome, certo or not obrigatorio))
    diz("  %-40s %s%s" % (nome, "ok" if certo else "FALTOU" if obrigatorio else "nao", "  " + extra if extra else ""))
    return certo


def ler(p, modo="r"):
    with open(p, modo, **({} if "b" in modo else {"encoding": "utf-8", "errors": "surrogateescape"})) as f:
        return f.read()


def grava(p, conteudo, modo=None):
    """Troca o arquivo de uma vez; se era um link, troca o link e nunca o arquivo apontado."""
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p + ".novo", "wb") as f:
        f.write(conteudo if isinstance(conteudo, bytes) else conteudo.encode("utf-8", "surrogateescape"))
    if modo is not None:
        os.chmod(p + ".novo", modo)
    elif os.path.exists(p) and not os.path.islink(p):
        shutil.copymode(p, p + ".novo")
    os.replace(p + ".novo", p)


def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def limpo(v):
    v = re.sub(r"[\w.+-]+(@|%40)[\w.-]+", "<email>", str(v))
    v = re.sub(r"\b(?!00000000480728C5)[0-9A-Fa-f]{16}\b", "<id16>", v, flags=re.I)
    return re.sub(r"[A-Za-z0-9+/=_.%!*$~-]{44,}", lambda m: "<%d>" % len(m.group()), v)


def baixar(url, destino, nome=""):
    """Baixa com progresso e continua de onde parou."""
    parte = destino + ".parte"
    for tentativa in range(5):
        tem = os.path.getsize(parte) if os.path.exists(parte) else 0
        try:
            q = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", **({"Range": "bytes=%d-" % tem} if tem else {})})
            with urllib.request.urlopen(q, timeout=60) as r:
                if tem and r.status != 206:
                    tem = 0
                total = tem + int(r.headers.get("Content-Length") or 0)
                visto = -1
                with open(parte, "ab" if tem else "wb") as f:
                    for b in iter(lambda: r.read(1 << 20), b""):
                        f.write(b)
                        tem += len(b)
                        if total and tem * 20 // total != visto:
                            visto = tem * 20 // total
                            diz("  %s %3d%%  (%d de %d MB)" % (nome or os.path.basename(destino), tem * 100 // total, tem // 10**6, total // 10**6))
            if not total or tem >= total:
                os.replace(parte, destino)
                return
        except OSError as e:
            if getattr(e, "code", None) == 416 and tem:
                os.replace(parte, destino)
                return
            if 400 <= (getattr(e, "code", None) or 0) < 500 and e.code not in (408, 429):
                raise OSError("%s respondeu %s" % (url, e))
            diz("  a conexao caiu (%s); tentando de novo..." % e)
            time.sleep(3 * (tentativa + 1))
    raise OSError("nao consegui baixar " + url)


# ------------------------------------------------------------------ configuracao
def carrega(a=None):
    C.update({"prefixo": H + "/.wine-office365", "runner": "", "idioma": "pt-BR", "dpi": 144, "composicao": "2108"})
    if os.path.exists(CONF):
        C.update(json.loads(ler(CONF)))
    for k in ("prefixo", "idioma", "dpi"):
        v = getattr(a, k, None)
        if v:
            C[k] = os.path.abspath(os.path.expanduser(v)) if k == "prefixo" else v
    if getattr(a, "fontes", None):
        C["fontes"] = a.fontes
    if not re.fullmatch(r"[a-z]{2,3}-[A-Z]{2}", C["idioma"]):
        fim("PARE: idioma invalido: %s (use a forma pt-BR, en-US, es-ES...)" % C["idioma"])
    global P, R, RAIZ, S32
    P, R = C["prefixo"], C["runner"]
    RAIZ, S32 = P + "/drive_c/Program Files/Microsoft Office/root", P + "/drive_c/windows/system32"


def salva():
    loc = C["idioma"].replace("-", "_")
    grava(CONF, json.dumps(C, indent=1) + "\n")
    q = lambda v: "'" + v.replace("'", "'\\''") + "'"
    grava(AMB, "# gerado pelo office365.py; lido por tudo que esta em %s/lancador\n" % PASTA.replace(H, "~") + "".join("export %s=%s\n" % (k, q(v)) for k, v in (
        ("O365_PREFIXO", P), ("O365_RUNNER", R), ("O365_PASTA", PASTA), ("O365_LOCALE", loc + ".UTF-8"), ("O365_LANGUAGE", loc + ":" + loc.split("_")[0]))))


# ------------------------------------------------------------------ wine
def ambiente(over="winemenubuilder=d;mscoree=d"):
    loc = C["idioma"].replace("-", "_")
    return dict(os.environ, WINEPREFIX=P, WINEDEBUG="-all", WINEDLLOVERRIDES=over, DISPLAY=os.environ.get("DISPLAY", ":0"),
                LC_ALL=loc + ".UTF-8", LANG=loc + ".UTF-8", LANGUAGE=loc + ":" + loc.split("_")[0],
                FEX_APP_CONFIG=R + "/share/fex-emu/Config.json", FEX_APP_CONFIG_LOCATION=R + "/share/fex-emu")


def wine(*a, over="winemenubuilder=d;mscoree=d", limite=300, prog="wine"):
    try:
        r = subprocess.run([R + "/bin/" + prog, *a], env=ambiente(over), timeout=limite, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        return r.returncode, r.stdout.decode("utf-8", "replace").replace("\r", "")
    except subprocess.TimeoutExpired:
        return -1, "passou de %d s" % limite


def fechar():
    """Encerra o Wine deste prefixo com cuidado e deixa o registro gravado em disco."""
    wine("-k", prog="wineserver", limite=60)
    wine("-w", prog="wineserver", limite=60)


def aberto():
    for d in glob.glob("/proc/[0-9]*"):
        try:
            if re.search(rb"(WINWORD|EXCEL|POWERPNT)\.EXE", ler(d + "/cmdline", "rb"), re.I) and ("WINEPREFIX=" + P).encode() in ler(d + "/environ", "rb").split(b"\0"):
                return True
        except OSError:
            continue
    return False


def valor(chave, nome):
    """Valor gravado no registro (com o Wine parado), sem as aspas, ou None."""
    raiz, k = chave.split("\\", 1)
    try:
        t = ler(P + ("/user.reg" if raiz == "HKCU" else "/system.reg"))
    except OSError:
        return None
    m = re.search(r"(?mi)^\[%s\][^\n]*\n((?:(?!\[).*\n?)*)" % re.escape(k.replace("\\", "\\\\")), t)
    v = re.search(r"(?mi)^%s=(.*)$" % ("@" if nome == "" else re.escape('"%s"' % nome.replace("\\", "\\\\"))), m[1]) if m else None
    return v[1].strip().strip('"').replace("\\\\", "\\") if v else None


def registrar(itens):
    """itens: [(chave, nome, valor str|int)]. Grava tudo de uma vez por um arquivo .reg."""
    longo = {"HKCU": "HKEY_CURRENT_USER", "HKLM": "HKEY_LOCAL_MACHINE"}
    t = "Windows Registry Editor Version 5.00\r\n"
    for chave in dict.fromkeys(i[0] for i in itens):
        raiz, k = chave.split("\\", 1)
        t += "\r\n[%s\\%s]\r\n" % (longo[raiz], k)
        for c, n, v in itens:
            if c == chave:
                e = lambda s: s.replace("\\", "\\\\").replace('"', '\\"')
                t += "%s=%s\r\n" % ('"%s"' % e(n) if n else "@", "dword:%08x" % v if isinstance(v, int) else '"%s"' % e(v))
    f = P + "/drive_c/office365.reg"
    grava(f, b"\xff\xfe" + t.encode("utf-16-le"))
    wine("reg", "import", r"C:\office365.reg")
    fechar()
    os.remove(f)
    certo = lambda c, n, v: valor(c, n) == ("dword:%08x" % v if isinstance(v, int) else v)
    faltam = [i for i in itens if not certo(*i)]
    for c, n, v in faltam:  # segunda tentativa, um por um
        wine("reg", "add", c, *(["/v", n] if n else ["/ve"]), "/t", "REG_DWORD" if isinstance(v, int) else "REG_SZ", "/d", str(v), "/f")
    if faltam:
        fechar()
    return [i for i in itens if not certo(*i)]


# ------------------------------------------------------------------ etapas
def requisitos():
    if os.getuid() == 0 and not os.environ.get("OFFICE365_ENSAIO"):
        fim("PARE: rode como o usuario do desktop, sem sudo")
    if os.uname().machine != "aarch64" and not os.environ.get("OFFICE365_ENSAIO"):
        fim("PARE: isto e para ARM64 (aarch64)")
    faltam = [p for p in ("cabextract", "curl", "iconv", "md5sum", "tar", "xz", "unzip", "xdg-mime", "dbus-launch") if not shutil.which(p)]
    r = subprocess.run([sys.executable, "-c", """
import gi
for n, v in (("Adw", "1"), ("Gtk", "4.0"), ("Secret", "1")): gi.require_version(n, v)
import requests"""], capture_output=True, text=True)
    if r.returncode:
        faltam.append("python (%s)" % (r.stderr.strip().splitlines() or ["?"])[-1][:90])
    if faltam:
        fim("PARE: faltam pacotes: %s\nNo Termux: su -c \"sh ~/ubuntu-chroot.sh office\"   ou, no Ubuntu com root: bash %s/dependencias.sh" % (", ".join(faltam), AQUI))
    loc = C["idioma"].replace("-", "_")
    if not re.search(r"(?mi)^%s\.utf-?8$" % loc, subprocess.run(["locale", "-a"], capture_output=True, text=True).stdout):
        fim("PARE: falta o idioma %s no Ubuntu. Rode como root: locale-gen %s.UTF-8" % (loc, loc))
    if not os.environ.get("DISPLAY"):
        fim("PARE: rode num terminal dentro do desktop XFCE (o login abre o Chrome)")
    livre = shutil.disk_usage(H).free / 1e9
    if livre < 14 and not instalado():
        fim("PARE: preciso de uns 14 GB livres (ha %.1f GB)" % livre)
    if aberto():
        fim("PARE: salve e feche o Word, o Excel e o PowerPoint antes")
    nota("pacotes, idioma e espaco", True, "%.0f GB livres" % livre)


def programas():
    """Copia o lancador, a ponte e os dados para ~/.local/share/office365 e cria o comando office365."""
    if os.path.realpath(AQUI) != os.path.realpath(PASTA):
        for d in ("lancador", "ponte", "dados"):
            novo = PASTA + "/" + d + ".novo"
            shutil.rmtree(novo, ignore_errors=True)
            shutil.copytree(AQUI + "/" + d, novo, ignore=shutil.ignore_patterns("__pycache__"))
            if os.path.isdir(PASTA + "/" + d):
                shutil.rmtree(PASTA + "/" + d)
            os.rename(novo, PASTA + "/" + d)
        for f in ("office365.py", "instala-odt.sh", "dependencias.sh", "runner.json"):
            shutil.copy2(AQUI + "/" + f, PASTA + "/" + f)
    grava(H + "/.local/bin/office365", '#!/bin/sh\nexec python3 "%s/office365.py" "$@"\n' % PASTA, 0o755)
    os.makedirs(CACHE, exist_ok=True)
    # o Chrome so pode ser aberto por este comando (docs/07); se o instalador de apps ja o criou, fica o dele
    aqui = next((x for x in (AQUI + "/../scripts/chroot/chrome-certo", AQUI + "/../chrome-certo", AQUI + "/dados/chrome-certo") if os.path.exists(x)), None)
    if aqui and os.path.realpath(aqui) != os.path.realpath(PASTA + "/dados/chrome-certo"):
        shutil.copy2(aqui, PASTA + "/dados/chrome-certo")
    if not os.path.exists(CHROME):
        grava(CHROME, ler(PASTA + "/dados/chrome-certo"), 0o755)
    nota("lancador, ponte de login e dados", all(os.path.exists(PASTA + x) for x in ("/lancador/vigia.py", "/ponte/bottles/backend/identity.py", "/dados/version.dll")))


def runner(pedido):
    info = json.loads(ler(AQUI + "/runner.json"))
    global R
    if pedido and os.path.isdir(pedido):
        R = C["runner"] = os.path.abspath(pedido)
    if not (R and os.path.exists(R + "/bin/wine")) or (pedido and os.path.isfile(pedido)):
        R = ""
        for d in (H + "/.local/share/bottles/runners/", H + "/.local/share/office365/runners/"):
            if not pedido and os.path.exists(d + info["nome"] + "/bin/wine"):
                R = d + info["nome"]
        if not R:
            z = os.path.abspath(pedido) if pedido else CACHE + "/" + info["arquivo"]
            if not os.path.exists(z):
                diz("== baixando o Soda modificado (%d MB)" % info["mb"])
                baixar(info["url"], z, "Soda")
            if not pedido and sha(z) != info["sha256"]:
                os.replace(z, z + ".defeito")
                fim("PARE: o pacote do Soda veio diferente do publicado; rode de novo para baixar outra vez")
            t = tempfile.mkdtemp(prefix="runner-", dir=CACHE)
            with zipfile.ZipFile(z) as f:
                f.extractall(t)
            inst = glob.glob(t + "/*/install.sh")
            r = subprocess.run(["bash", inst[0]], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True) if len(inst) == 1 else None
            shutil.rmtree(t)
            m = re.search(r"(?m)^RESULTADO: .*?(/\S+)", r.stdout) if r else None
            if not m:
                fim("PARE: o pacote do Soda nao instalou: %s" % (r.stdout[-400:] if r else "zip sem install.sh"))
            R = m[1]
    C["runner"] = R
    salva()
    v = wine("--version")[1].strip()
    nota("Soda (Wine + FEX)", v.startswith("wine-"), "%s, %s" % (os.path.basename(R), v))
    if not v.startswith("wine-"):
        fim("PARE: o Wine nao abriu. Rode: %s/bin/wine --version" % R)
    baixado = CACHE + "/" + info["arquivo"]
    if os.path.exists(baixado):   # ja instalado; so ocuparia espaco
        os.remove(baixado)


def odt(pedido):
    """Deixa o setup.exe do instalador da Microsoft em ~/.cache/office365/odt e devolve a pasta."""
    d = CACHE + "/odt"
    os.makedirs(d, exist_ok=True)
    if not (os.path.exists(d + "/setup.exe") and not pedido):
        achados = [pedido] if pedido else sorted(glob.glob(H + "/Downloads/officedeploymenttool*.exe"), key=os.path.getmtime)[-1:]
        if not achados:
            diz("== baixando o instalador do Office (Office Deployment Tool) da Microsoft")
            erros = []
            for origem in ("cdn", "pagina"):
                try:
                    if origem == "cdn":   # o mesmo servidor de onde o Office e baixado
                        url, arq = CDN_ODT, d + "/setup-novo.exe"
                    else:
                        with urllib.request.urlopen(urllib.request.Request(PAGINA_ODT, headers={"User-Agent": "Mozilla/5.0"}), timeout=60) as r:
                            m = re.search(r"https://download\.microsoft\.com/[^\"'\\<> ]+officedeploymenttool[^\"'\\<> ]*\.exe", r.read().decode("utf-8", "replace"))
                        if not m:
                            raise OSError("a pagina mudou")
                        url, arq = m[0], d + "/odt.exe"
                    baixar(url, arq, "ODT")
                    with open(arq, "rb") as f:
                        if f.read(2) != b"MZ":
                            raise OSError("o arquivo recebido nao e um programa")
                    achados = [arq]
                    break
                except OSError as e:
                    erros.append("%s: %s" % (origem, e))
            if not achados:
                fim("PARE: nao consegui baixar o instalador (%s).\nBaixe pelo Chrome em %s e rode: office365 instalar --odt ~/Downloads/officedeploymenttool_....exe" % ("; ".join(erros), PAGINA_ODT))
        a = os.path.expanduser(achados[0])
        if not os.path.exists(a):
            fim("PARE: nao achei %s" % a)
        t = tempfile.mkdtemp(prefix="odt-", dir=CACHE)
        subprocess.run(["cabextract", "-q", "-d", t, "-F", "setup.exe", a], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        fonte = t + "/setup.exe" if os.path.exists(t + "/setup.exe") else a if os.path.basename(a).lower() in ("setup.exe", "setup-novo.exe") else ""
        if fonte:
            shutil.copy2(fonte, d + "/setup.exe")
        shutil.rmtree(t)
        if not fonte:
            fim("PARE: %s nao e o Office Deployment Tool" % a)
    fora = ("Access", "Bing", "Groove", "Lync", "OneDrive", "OneNote", "Outlook", "Publisher", "Teams")
    grava(d + "/configuration.xml", """<Configuration>
  <Add OfficeClientEdition="64" Channel="Current" Version="%s">
    <Product ID="O365HomePremRetail">
      <Language ID="%s" />
%s    </Product>
  </Add>
  <Updates Enabled="FALSE" />
  <Display Level="None" AcceptEULA="TRUE" />
</Configuration>
""" % (VERSAO_OFFICE, C["idioma"].lower(), "".join('      <ExcludeApp ID="%s" />\n' % x for x in fora)))
    nota("instalador da Microsoft (ODT)", True, "o mesmo usado pelo autor" if sha(d + "/setup.exe") == ODT_USADO else "versao diferente da usada pelo autor")
    return d


def instalado():
    return all(os.path.exists(RAIZ + "/Office16/" + a[2] + ".EXE") for a in APPS)


def office(pasta_odt):
    if instalado():
        return nota("Word, Excel e PowerPoint", True, "ja instalados, versao %s" % versao())
    if os.path.exists(P + "/drive_c") and not os.path.exists(P + "/.office365"):
        fim("PARE: %s ja existe e nao foi criado por este instalador; use --prefixo com outra pasta" % P)
    os.makedirs(P, exist_ok=True)
    open(P + "/.office365", "a").close()
    if not os.path.exists(P + "/system.reg"):
        diz("== criando o Windows do Office em %s (1 a 3 minutos)" % P.replace(H, "~"))
        wine("wineboot", "-u", over="winemenubuilder=d;mscoree=d;mshtml=d", limite=1200)
        fechar()
    if not os.path.isdir(P + "/drive_c/windows/syswow64"):
        fim("PARE: o prefixo nao foi criado direito em %s" % P)
    diz("== instalando o Office %s em %s (baixa uns 3 GB; no tablet do autor levou uns 10 minutos)" % (VERSAO_OFFICE, C["idioma"]))
    log, est = CACHE + "/instalacao.log", {"n": "0", "t": time.time(), "fim": False, "avisou": False}

    def vigia():
        while not est["fim"]:
            time.sleep(15)
            if not est["avisou"] and time.time() - est["t"] > 1800:
                est["avisou"] = True
                diz("  AVISO: 30 min parado em %s%%. Se quiser, cancele com Ctrl+C e rode de novo" % est["n"])
    threading.Thread(target=vigia, daemon=True).start()
    p = subprocess.Popen(["bash", AQUI + "/instala-odt.sh", P, pasta_odt, R], env=ambiente(), stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
    try:
        with open(log, "a") as f:
            f.write("\n##### %s\n" % time.strftime("%d/%m/%Y %H:%M:%S"))
            for b in p.stdout:
                l = re.sub(r"\x1b\[[0-9;]*m", "", b.decode("utf-8", "replace")).rstrip()
                f.write(l + "\n")
                f.flush()
                m = re.search(r"total progress is now (\d+)", l)
                if m and m[1] != est["n"]:
                    est.update(n=m[1], t=time.time())
                    diz("  %s  %s%%" % (time.strftime("%H:%M"), m[1]))
                elif not m and re.match(r"==>|\[erro\]|\[aviso\]|setup\.exe terminou|\d+:.*(failure|Error)", l):
                    diz("  " + limpo(l)[:200])
        p.wait()
    except KeyboardInterrupt:
        p.terminate()
        fechar()
        fim("cancelado; rode de novo para continuar")
    est["fim"] = True
    fechar()
    if not instalado():
        fim("PARE: o Office nao terminou de instalar; veja %s" % log.replace(H, "~"))
    nota("Word, Excel e PowerPoint", True, "versao %s" % versao())


def versao():
    return valor(r"HKLM\Software\Microsoft\Office\ClickToRun\Configuration", "VersionToReport") or "?"


def navegador():
    """O botao Entrar do Office 2108 abre uma pagina dentro do proprio Office: precisa do mshtml com o Wine Gecko."""
    def feito():
        t = ler(P + "/system.reg")
        return bool(re.search(r"\[Software\\\\Wine\\\\MSHTML\\\\[\d.]+\][^\[]*?\"GeckoPath\"=\"[^\"]+\"", t)) and "clsid\\\\{25336920-03f9-11cf-8fd0-00aa00686f13}\\\\inprocserver32]" in t.lower()
    if not feito():
        # deixa o pacote onde o Wine procura antes de perguntar: assim nenhuma janela precisa de clique
        g = (os.environ.get("XDG_CACHE_HOME") or H + "/.cache") + "/wine/" + GECKO[0]
        try:
            if not os.path.exists(g):
                os.makedirs(os.path.dirname(g), exist_ok=True)
                baixar(GECKO[1] + GECKO[0], g, "Wine Gecko")
            if sha(g) != GECKO[2]:
                os.remove(g)
                raise OSError("o arquivo veio diferente do esperado")
        except OSError as e:
            diz("  Wine Gecko: %s. Se abrir uma janela pedindo para instala-lo, aceite" % e)
        wine("regsvr32", "/s", "mshtml.dll")
        wine(r"C:\windows\syswow64\regsvr32.exe", "/s", "mshtml.dll")
        wine("control.exe", "appwiz.cpl", "install_gecko", limite=900)
        fechar()
    nota("navegador embutido (Gecko)", feito())


def ajustes():
    """Tudo que e registro ou arquivo do prefixo. Os motivos estao em docs/11."""
    itens = [(r"HKCU\Control Panel\Desktop", "LogPixels", int(C["dpi"])),
             (r"HKCU\Software\Wine\WineBrowser", "Browsers", CHROME),
             ("HKCU\\" + COMUM + r"\LanguageResources", "PreferredEditingLanguage", C["idioma"]),
             ("HKCU\\" + COMUM + r"\LanguageResources", "PreviousPreferredEditingLanguage", C["idioma"])]
    # extensao de pastas da nuvem: sem este registro o Office nao salva no OneDrive
    dlls = [os.path.join(d, n) for d, _, ns in os.walk(RAIZ) for n in ns if n.lower() == "wxpnse.dll" and "x86" not in d.lower()]
    if dlls:
        w = "C:" + max(dlls, key=os.path.getsize)[len(P + "/drive_c"):].replace("/", "\\")
        k = r"HKLM\Software\Classes\CLSID" + "\\" + WXPNSE
        itens += [(k, "", "Microsoft Office Namespace Extension"), (k + r"\InprocServer32", "", w), (k + r"\InprocServer32", "ThreadingModel", "Apartment"), (k + r"\ShellFolder", "Attributes", 0xf0040149)]
    # marca do botao Salvamento Automatico (U+E10B): existe so na Segoe UI Symbol, que nao vem com o Wine
    segoe = valor(r"HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts", "Segoe UI Symbol (TrueType)")
    if not segoe:
        grava(glob.glob(P + "/drive_c/[wW]indows/[fF]onts")[0] + "/" + FONTE, ler(PASTA + "/dados/" + FONTE, "rb"))
        itens += [(r"HKLM\Software\Microsoft\Windows NT\CurrentVersion\Fonts", NOME_FONTE + " (TrueType)", FONTE),
                  (r"HKCU\Software\Wine\Fonts\Replacements", "Segoe UI Symbol", NOME_FONTE)]
    ui = composicao(C["composicao"], so_itens=True)
    faltam = registrar(itens + ui)
    nomes = {i[0] for i in faltam}
    nota("escala, idioma e links pelo Chrome certo", not any(n.startswith("HKCU") and "Fonts" not in n for n in nomes), "%d%%, %s" % (int(C["dpi"]) * 100 // 96, C["idioma"]))
    nota("pastas do OneDrive ao salvar (WXPNSE)", bool(dlls) and not any(WXPNSE in n for n in nomes))
    nota("simbolo do Salvamento Automatico", not any("Fonts" in n for n in nomes))
    nota("composicao de janelas", not any("WindowsRuntime" in n for n in nomes), "windows.ui " + ("validada com a 2108" if ui and "2108" in ui[0][2] else "do runner"))
    protecao()


def composicao(qual, so_itens=False):
    """2108: a windows.ui validada com o Office 2108; nova: a do runner, com as correcoes de rolagem e animacao feitas para a 2105."""
    outra = R + "/share/office365/windows.ui.2108.dll"
    dll = "windows.ui.dll"
    if qual == "2108" and os.path.exists(outra):
        dll = "windows.ui.2108.dll"
        if not os.path.exists(S32 + "/" + dll) or sha(S32 + "/" + dll) != sha(outra):
            grava(S32 + "/" + dll, ler(outra, "rb"))
    itens = [(r"HKLM\Software\Microsoft\WindowsRuntime\ActivatableClassId" + "\\" + c, "DllPath", "C:\\windows\\system32\\" + dll) for c in CLASSES_UI]
    if so_itens:
        return itens
    if qual not in ("2108", "nova"):
        fim("use: office365 composicao 2108|nova")
    if aberto():
        fim("PARE: salve e feche o Office antes")
    C["composicao"] = qual
    salva()
    fechar()
    diz("RESULTADO: %s, o Office usa agora a %s" % ("FALTOU" if registrar(itens) else "ok", dll))


def protecao():
    """version.dll nossa: contorna uma queda rara do AppV ao abrir. So liga se o trecho do Office for o conhecido e o teste passar."""
    apps = [a[2] + ".EXE" for a in APPS]
    chave = r"HKCU\Software\Wine\AppDefaults\%s\DllOverrides"
    ok = False
    for n in os.listdir(RAIZ + "/Office16"):
        if n.lower() == "appvisvsubsystems64.dll":
            d = ler(RAIZ + "/Office16/" + n, "rb")
            i = d.find(bytes.fromhex("c64308014883c4205bc3"), 0xC5574)
            ok = i == 0xC5574 and d[i - 0x24:i - 0x1b] == bytes.fromhex("40534883ec20488bd9")
    if not ok:
        return nota("protecao contra queda ao abrir", False, "esta versao do Office tem outro codigo; fica sem ela", obrigatorio=False)
    alvo, nossa = S32 + "/version.dll", ler(PASTA + "/dados/version.dll", "rb")
    if not os.path.exists(alvo) or ler(alvo, "rb") != nossa:
        copia = CACHE + "/version.dll.original"
        if os.path.exists(alvo) and b"protecao2108" not in ler(alvo, "rb"):
            shutil.copy2(alvo, copia)
        grava(alvo, nossa, 0o644)
    t = P + "/drive_c/teste-protecao"
    os.makedirs(t, exist_ok=True)
    for n in ("teste2108.exe", "AppVIsvSubsystems64.dll"):
        shutil.copy2(PASTA + "/dados/teste-protecao/" + n, t + "/" + n)
    faltam = registrar([(chave % a, "version", "native,builtin") for a in apps + ["teste2108.exe"]])
    rc, _ = wine(r"C:\teste-protecao\teste2108.exe", limite=180)
    fechar()
    shutil.rmtree(t, ignore_errors=True)
    certo = rc == 77 and not faltam
    if not certo:
        for a in apps:
            wine("reg", "delete", chave % a, "/v", "version", "/f")
        fechar()
    nota("protecao contra queda ao abrir", certo, "200 de 200 no teste" if certo else "o teste falhou (codigo %s); desliguei" % rc, obrigatorio=False)


# ------------------------------------------------------------------ conta
def ctx():
    return hashlib.sha256(P.encode()).hexdigest()


def cofre():
    """ok, bloqueado ou ausente. Nunca mostra o conteudo."""
    import gi
    gi.require_version("Secret", "1")
    from gi.repository import GLib, Secret
    pega = lambda s: Secret.Collection.for_alias_sync(s, "default", Secret.CollectionFlags.NONE, None)
    try:
        s = Secret.Service.get_sync(Secret.ServiceFlags.OPEN_SESSION | Secret.ServiceFlags.LOAD_COLLECTIONS, None)
        c = pega(s)
        if c is None:
            diz("  ainda nao ha um cofre de senhas; vai abrir uma janela para criar (senha em branco = sem senha, como no tablet do autor)")
            c = Secret.Collection.create_sync(s, "Default keyring", "default", Secret.CollectionCreateFlags.NONE, None)
        if c is not None and c.get_locked():
            diz("  o cofre esta trancado; se abrir uma janela pedindo a senha do chaveiro, digite")
            s.unlock_sync([c], None)
            c = pega(s)
    except GLib.Error as e:
        diz("  cofre: " + limpo(e.message)[:150])
        return "ausente"
    return "ausente" if c is None else "bloqueado" if c.get_locked() else "ok"


def conta(entrar=True):
    if subprocess.run(["bash", PASTA + "/lancador/lancar.sh", "--registrar"]).returncode:
        return nota("conta Microsoft", False, "nao registrei o endereco de volta do login")
    if cofre() != "ok":
        return nota("conta Microsoft", False, "o cofre de senhas do Linux nao abriu; veja docs/08")
    os.environ["IDENTITY_MSA_TICKET"] = "1"
    sys.path.insert(0, PASTA + "/ponte")
    sys.dont_write_bytecode = True
    erros, sys.stderr = sys.stderr, open(os.devnull, "w")  # o texto interno da ponte atrapalha
    from bottles.backend import identity as i
    novo = i.SecretTokenStore(ctx())

    def testar():
        for e in ESCOPOS:
            try:
                i.MicrosoftIdentityProvider(novo).get_token(i._MSA_CLIENT, "consumers", e, "")
            except i.AuthenticationError as x:
                return limpo(x)[:150]
        return "" if novo.accounts(i._MSA_CLIENT, "consumers") else "a conta nao ficou no cofre"
    try:
        erro = testar() if novo.load(i._MSA_CLIENT, "") else "nenhuma conta ainda"
        if erro and entrar and "token endpoint failed" not in erro:
            diz("  abrindo o Chrome para voce entrar na sua conta Microsoft. Ao final, permita abrir o link (xdg-open)")
            i.MicrosoftIdentityProvider(novo).authorize(i._MSA_CLIENT, "consumers", PRINCIPAL, "")
            erro = testar()
    except i.AuthenticationError as x:
        erro = limpo(x)[:150]
    finally:
        sys.stderr = erros
    return nota("conta Microsoft", not erro, erro or "bilhetes ok")


# ------------------------------------------------------------------ menu e arquivos
def png(w, h, linhas):
    def parte(n, d):
        return struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
    return b"\x89PNG\r\n\x1a\n" + parte(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + parte(b"IDAT", zlib.compress(b"".join(b"\0" + l for l in linhas), 9)) + parte(b"IEND", b"")


def icones(arq):
    """{tamanho: png} do primeiro grupo de icones do programa instalado (o que o Windows mostra)."""
    d = ler(arq, "rb")
    o = struct.unpack_from("<I", d, 0x3c)[0]
    if d[:2] != b"MZ" or d[o:o + 4] != b"PE\0\0":
        return {}
    n, t = struct.unpack_from("<H", d, o + 6)[0], struct.unpack_from("<H", d, o + 20)[0]
    dirs = o + 24 + (112 if struct.unpack_from("<H", d, o + 24)[0] == 0x20b else 96)
    sec = [struct.unpack_from("<IIII", d, o + 24 + t + 40 * i + 8) for i in range(n)]

    def off(rva):
        for vs, va, rs, ro in sec:
            if va <= rva < va + max(vs, rs):
                return rva - va + ro
        raise ValueError(rva)
    rva = struct.unpack_from("<I", d, dirs + 16)[0]
    if not rva:
        return {}
    r = off(rva)

    def lista(p):
        a, b = struct.unpack_from("<HH", d, r + p + 12)
        return [struct.unpack_from("<II", d, r + p + 16 + 8 * i) for i in range(a + b)]

    def dado(p):  # primeiro idioma
        while p & 0x80000000:
            p = lista(p & 0x7fffffff)[0][1]
        a, tam = struct.unpack_from("<II", d, r + p)
        return d[off(a):off(a) + tam]
    tipos = {i: p & 0x7fffffff for i, p in lista(0) if not i & 0x80000000}
    if 14 not in tipos or 3 not in tipos:
        return {}
    soltos, saida = dict(lista(tipos[3])), {}
    grupo = dado(lista(tipos[14])[0][1])
    for i in range(struct.unpack_from("<H", grupo, 4)[0]):
        ident = struct.unpack_from("<HIH", grupo, 6 + 14 * i + 6)[2]
        if ident not in soltos:
            continue
        b = dado(soltos[ident])
        if b[:8] == b"\x89PNG\r\n\x1a\n":
            w, h = struct.unpack_from(">II", b, 16)
            if w == h:
                saida[w] = b
            continue
        cab, w, h, _, bits, comp = struct.unpack_from("<IiiHHI", b)
        h //= 2
        if bits != 32 or comp or w != h or len(b) < cab + w * h * 4 or w in saida:
            continue
        linhas = []
        for y in range(h - 1, -1, -1):
            l = bytearray(b[cab + y * w * 4:cab + (y + 1) * w * 4])
            l[0::4], l[2::4] = l[2::4], l[0::4]
            linhas.append(bytes(l))
        saida[w] = png(w, h, linhas)
    return saida


def poe_icones(nome, app, extra):
    fontes = [f for f in glob.glob(RAIZ + "/[vV][fF][sS]/[wW]indows/[iI]nstaller/*/*") if os.path.basename(f).lower() == extra]
    for f in fontes + [RAIZ + "/Office16/" + app + ".EXE"]:
        try:
            ic = icones(f)
        except (OSError, ValueError, struct.error, IndexError):
            ic = {}
        bons = [t for t in sorted(ic) if t in (16, 22, 24, 32, 36, 48, 64, 72, 96, 128, 192, 256, 512)]
        if bons and max(bons) >= 48:
            for t in bons:
                grava(DADOS + "/icons/hicolor/%dx%d/apps/office365-%s.png" % (t, t, nome), ic[t], 0o644)
            return "office365-" + nome
    return "x-office-" + {"word": "document", "excel": "spreadsheet", "powerpoint": "presentation"}[nome]


def menu():
    outro = DADOS + "/applications/office365-word.desktop"
    if os.path.exists(outro) and "office365-abrir" in ler(outro):
        return nota("menu Office 365", False, "ja existe um menu de outra instalacao (menu365.py); nao mexi", obrigatorio=False)
    linhas = []
    for nome, titulo, app, extra, texto in APPS:
        icone = poe_icones(nome, app, extra)
        base = "[Desktop Entry]\nType=Application\nVersion=1.0\nName=%s\nComment=%s\nExec=bash \"%s/lancador/%s\" %s%s\nIcon=%s\nTerminal=false\nStartupNotify=true\nStartupWMClass=%s.exe\n"
        grava(DADOS + "/applications/office365-%s.desktop" % nome, base % (titulo, texto, PASTA, "abrir.sh", app, "", icone, app.lower()) + "Categories=X-Office365;\n", 0o644)
        grava(DADOS + "/applications/office365-abre-%s.desktop" % nome, base % (titulo, texto, PASTA, "arquivo.sh", app, " %F", icone, app.lower())
              + "NoDisplay=true\nMimeType=%s;\n" % ";".join(TIPOS[nome][0] + TIPOS[nome][1]), 0o644)
        linhas.append("            <Filename>office365-%s.desktop</Filename>" % nome)
    grava(DADOS + "/desktop-directories/office365.directory", "[Desktop Entry]\nType=Directory\nVersion=1.0\nName=Office 365\nComment=Word, Excel e PowerPoint\nIcon=applications-office\n", 0o644)
    grava(CONFIG + "/menus/applications-merged/office365.menu", """<!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN"
  "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd">
<Menu>
    <Name>Xfce</Name>
    <Menu>
        <Name>Office 365</Name>
        <Directory>office365.directory</Directory>
        <Include>
%s
        </Include>
        <Layout>
%s
        </Layout>
    </Menu>
</Menu>
""" % ("\n".join(linhas), "\n".join(linhas)), 0o644)
    if shutil.which("update-desktop-database"):
        subprocess.run(["update-desktop-database", DADOS + "/applications"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    nota("menu Office 365", True, "menu de aplicativos > Office 365")


def padrao():
    """doc/docx, xls/xlsx e ppt/pptx abrem no Office com dois cliques."""
    f = CONFIG + "/mimeapps.list"
    r, novos = [[None, []]], {t: "office365-abre-%s.desktop" % n for n, (ts, _) in TIPOS.items() for t in ts}
    for l in (ler(f).splitlines() if os.path.exists(f) else []):
        m = re.match(r"\s*\[(.*)\]\s*$", l)
        if m:
            r.append([m[1], []])
        else:
            r[-1][1].append(l)
    if not any(s == "Default Applications" for s, _ in r):
        r.append(["Default Applications", []])
    feito = False
    for s, ls in r:
        if s == "Default Applications":
            ls[:] = [l for l in ls if l.split("=", 1)[0].strip() not in novos]
            if not feito:
                while ls and not ls[-1].strip():
                    ls.pop()
                ls += ["%s=%s" % kv for kv in novos.items()] + [""]
                feito = True
    if os.path.exists(f) and not os.path.exists(f + ".antes-office365"):
        shutil.copy2(f, f + ".antes-office365")
    grava(f, "\n".join(l for s, ls in r for l in (["[%s]" % s] if s is not None else []) + ls).strip("\n") + "\n")
    nota("abrir doc, xls e ppt com dois cliques", all("%s=%s" % kv in ler(f) for kv in novos.items()))


# ------------------------------------------------------------------ fontes na nuvem
WINDOWS10 = set("""arial|arial black|bahnschrift|calibri|calibri light|cambria|cambria math|candara|candara light|comic sans ms|consolas|constantia|corbel|corbel light|
courier new|ebrima|franklin gothic|franklin gothic medium|gabriola|gadugi|georgia|impact|ink free|javanese text|leelawadee ui|lucida sans unicode|malgun gothic|
microsoft himalaya|microsoft jhenghei|microsoft jhenghei ui|microsoft new tai lue|microsoft phagspa|microsoft sans serif|microsoft tai le|microsoft yahei|microsoft yahei ui|
microsoft yi baiti|mingliu-extb|pmingliu-extb|mingliu_hkscs-extb|mongolian baiti|ms gothic|ms pgothic|ms ui gothic|mv boli|myanmar text|nirmala ui|palatino linotype|
segoe print|segoe script|segoe ui|segoe ui black|segoe ui emoji|segoe ui historic|segoe ui symbol|simsun|nsimsun|simsun-extb|sylfaen|symbol|tahoma|times new roman|
trebuchet ms|verdana|webdings|wingdings|yu gothic|yu gothic ui|sitka banner|sitka display|sitka heading|sitka small|sitka subheading|sitka text""".replace("\n", "").split("|"))


def fonte_valida(d):
    if d[:4] == b"ttcf":
        return len(d) > 200
    if d[:4] not in (b"\0\1\0\0", b"OTTO", b"true") or len(d) < 200:
        return False
    return all(sum(struct.unpack_from(">II", d, 12 + 16 * i + 8)) <= len(d) for i in range(struct.unpack_from(">H", d, 4)[0]))


def avisa(texto):
    if shutil.which("notify-send"):
        subprocess.run(["notify-send", "-i", "applications-office", "Office 365", texto], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def fontes_auto():
    """Chamado pelo vigia quando um app fecha: baixa uma vez as fontes escolhidas na instalacao (--fontes)."""
    import fcntl
    qual, marca = C.get("fontes"), PASTA + "/fontes-prontas"
    if qual not in ("windows", "tudo") or os.path.exists(marca) and ler(marca).strip() in (qual, "tudo"):
        return
    os.makedirs(CACHE, exist_ok=True)
    trava = open(CACHE + "/fontes.trava", "w")
    try:
        fcntl.flock(trava, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return diz("ja estou baixando as fontes")
    fontes(qual, auto=True)
    grava(marca, qual + "\n")


def fontes(qual, auto=False):
    import concurrent.futures as cf
    if qual == "auto":
        return fontes_auto()
    if qual not in ("ver", "windows", "tudo"):
        fim("use: office365 fontes ver|windows|tudo")
    pastas = [d for d in glob.glob(P + "/drive_c/users/*/AppData/Local/Microsoft/FontCache/*") if re.search(r"/\d+$", d) and os.path.isdir(d)]
    listas = [f for d in pastas for f in glob.glob(d + "/**/*", recursive=True) if re.match(r"listall.*\.json$", os.path.basename(f), re.I) and os.path.getsize(f) > 1000]
    if not listas:
        fim("PARE: o Office ainda nao baixou o catalogo. Abra o Word com internet, escolha na lista uma fonte com o icone de nuvem, feche e rode de novo")
    lista = max(listas, key=os.path.getmtime)
    b = re.match(r".*/FontCache/\d+", lista)[0]
    d = ler(lista, "rb")
    j = json.loads(d.decode("utf-16" if d[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-8-sig"))
    todas = {}

    def anda(o, fam):
        if isinstance(o, dict):
            fam = o["f"] if isinstance(o.get("f"), str) else fam
            i = str(o.get("id", ""))
            if fam and re.fullmatch(r"\d{8,14}", i):
                t = str(o.get("t", "")).lower().strip(".")
                todas[i] = (fam, i, t if t in ("ttf", "ttc", "otf") else "ttf", str(o.get("dn") or o.get("gn") or fam))
            o = list(o.values())
        if isinstance(o, list):
            for v in o:
                if isinstance(v, (dict, list)):
                    anda(v, fam)
    anda(j, None)
    v = "%s.%s" % (j.get("MajorVersion"), j.get("MinorVersion"))
    caminho = lambda f: "%s/CloudFonts/%s/%s.%s" % (b, f[0], f[1], f[2])
    disco = [f for f in glob.glob(b + "/CloudFonts/*/*.*") if re.search(r"/\d{8,14}\.(ttf|ttc|otf)$", f, re.I)]
    batem = [f for f in disco if f.lower() in {caminho(x).lower() for x in todas.values()}]
    if not re.fullmatch(r"\d+\.\d+", v) or len(batem) < len(disco) * 0.6 or len(batem) < 3 and os.path.basename(b) != "4":  # FontCache/4: o lugar visto na 2108
        fim("PARE: preciso ver onde o Office guarda as fontes: use no Word umas 3 fontes com o icone de nuvem e rode de novo (versao %s, %d no disco, %d reconhecidas)" % (v, len(disco), len(batem)))
    win = [f for f in todas.values() if f[0].lower() in WINDOWS10 or f[3].lower() in WINDOWS10]
    for nome, fs in (("windows", win), ("tudo", list(todas.values()))):
        diz("%-8s %4d fontes, faltam %d" % (nome, len(fs), sum(not os.path.exists(caminho(f)) for f in fs)))
    if qual == "ver":
        return
    falta = [f for f in (win if qual == "windows" else todas.values()) if not os.path.exists(caminho(f))]
    os.environ["RES_OPTIONS"] = "single-request-reopen timeout:1 attempts:4"

    def pega(i):
        for n in range(4):
            try:
                with urllib.request.urlopen(urllib.request.Request("https://fs.microsoft.com/fs/%s/rawguids/%s" % (v, i), headers={"User-Agent": "Mozilla/5.0"}), timeout=60) as r:
                    return r.read()
            except OSError:
                if n == 3:
                    raise
                time.sleep(1 + 2 * n)
    if falta and batem:
        pequena = min(batem, key=os.path.getsize)
        try:
            prova = pega(re.search(r"(\d+)\.\w+$", pequena)[1])
        except OSError as e:
            fim("PARE: o servidor de fontes da Microsoft nao respondeu (%s)" % e)
        if prova != ler(pequena, "rb"):
            fim("PARE: a fonte de prova veio diferente da que o Office guardou; nada foi baixado")
    if falta and auto:
        avisa("Baixando %d fontes do Office em segundo plano" % len(falta))

    def uma(f):
        if parou:
            raise OSError(parou[0])
        if shutil.disk_usage(b).free < 2 << 30:
            parou.append("menos de 2 GB livres")
            raise OSError(parou[0])
        x = pega(f[1])
        if not fonte_valida(x):
            raise OSError("nao e uma fonte")
        grava(caminho(f), x, 0o644)
    ruins, parou, n, t = [], [], 0, time.time()
    with cf.ThreadPoolExecutor(6) as ex:
        ts = {ex.submit(uma, f): f for f in falta}
        for x in cf.as_completed(ts):
            n += 1
            if x.exception():
                ruins.append(ts[x][3])
                if len(ruins) == n == 12 and not parou:
                    parou.append("o servidor de fontes da Microsoft nao respondeu")
            if time.time() - t > 5 or n == len(falta):
                t = time.time()
                diz("  %d de %d" % (n, len(falta)))
    if ruins:
        fim("RESULTADO: nao vieram %d (%s). %s" % (len(ruins), parou[0] if parou else ", ".join(ruins[:6]), "Tento de novo quando um app for fechado" if auto else "Rode de novo"))
    diz("RESULTADO: ok. Feche e abra o Word")
    if falta and auto:
        avisa("Fontes prontas: aparecem na proxima vez que voce abrir o Word")


# ------------------------------------------------------------------ comandos
def resumo(ok="abra pelo menu Office 365 ou: office365 word"):
    ruins = [n for n, c in RES if not c]
    diz("RESULTADO: " + ("ok, " + ok if not ruins else "FALTOU: " + ", ".join(ruins)))
    sys.exit(1 if ruins else 0)


def termos(a):
    """O instalador da Microsoft roda sem janela; quem aceita os termos e a pessoa, aqui."""
    if instalado() or a.aceito_termos or C.get("termos"):
        return
    diz("O Office e da Microsoft e precisa da sua assinatura do Microsoft 365.")
    diz("Termos: https://www.microsoft.com/useterms")
    try:
        r = input("Voce leu e aceita os termos da Microsoft para o Office? [s/N] ").strip().lower() if sys.stdin.isatty() else ""
    except EOFError:
        r = ""
    if r not in ("s", "sim", "y", "yes"):
        fim("PARE: sem aceitar os termos o Office nao e instalado. Para responder, rode num terminal: python3 %s instalar" % os.path.realpath(__file__).replace(H, "~"))
    C["termos"] = time.strftime("%Y-%m-%d")
    salva()


def instalar(a):
    diz("== Office 365 no Ubuntu ARM64: %s, prefixo %s" % (C["idioma"], P.replace(H, "~")))
    C.setdefault("fontes", "tudo")
    termos(a)
    requisitos()
    programas()
    runner(os.path.expanduser(a.runner) if a.runner else "")
    salva()
    if not instalado():
        office(odt(a.odt))
    else:
        nota("Word, Excel e PowerPoint", True, "versao %s" % versao())
    fechar()
    navegador()
    ajustes()
    if not a.sem_menu:
        menu()
        if not a.sem_padrao:
            padrao()
    if not a.sem_conta:
        conta()
    diz("Na primeira vez, abra o Word, clique em Entrar e use a mesma conta (docs/10).")
    if C["fontes"] != "nao":
        diz("As fontes na nuvem do Office (%s) baixam sozinhas depois que voce fechar o primeiro app." % C["fontes"])
    resumo()


def ajustar(a):
    if not instalado():
        fim("PARE: o Office nao esta instalado em %s; use: office365 instalar" % P)
    if aberto():
        fim("PARE: salve e feche o Word, o Excel e o PowerPoint antes")
    programas()
    runner(os.path.expanduser(a.runner) if a.runner else "")
    salva()
    fechar()
    navegador()
    ajustes()
    if not a.sem_menu:
        menu()
        if not a.sem_padrao:
            padrao()
    if not a.sem_conta:
        conta(entrar=False)
    resumo()


def ver():
    diz("prefixo     %s" % P.replace(H, "~"))
    diz("runner      %s" % (R.replace(H, "~") or "nenhum"))
    if not instalado():
        return diz("Office      nao instalado; use: office365 instalar")
    diz("Office      %s, idioma %s, escala %d%%%s" % (versao(), C["idioma"], int(C["dpi"]) * 100 // 96, ", aberto agora" if aberto() else ""))
    diz("composicao  %s" % (valor(r"HKLM\Software\Microsoft\WindowsRuntime\ActivatableClassId\Windows.UI.Composition.Compositor", "DllPath") or "?"))
    diz("protecao    %s" % ("ligada" if valor(r"HKCU\Software\Wine\AppDefaults\WINWORD.EXE\DllOverrides", "version") else "desligada"))
    for nome, padrao_ in (("abertura-*.log", "aberturas guardadas"), ("queda-*.log", "quedas ao abrir"), ("reparo-*.txt", "quedas evitadas pela protecao")):
        diz("%-11s %d" % ("", len(glob.glob(CACHE + "/" + nome))) + " " + padrao_)
    diz("registros em %s" % CACHE.replace(H, "~"))


def abrir(app, arquivos):
    if not instalado():
        fim("PARE: o Office nao esta instalado; use: office365 instalar")
    cod = next(a[2] for a in APPS if a[0] == app)
    if arquivos:
        os.execvp("bash", ["bash", PASTA + "/lancador/arquivo.sh", cod, *arquivos])
    os.execvp("bash", ["bash", PASTA + "/lancador/abrir.sh", cod])


def parar():
    if aberto() and sys.stdin.isatty() and input("Ha um Office aberto; o que nao foi salvo se perde. Encerrar? [s/N] ").strip().lower() != "s":
        fim("cancelado")
    aviso = CACHE + "/encerrando"  # o vigia nao trata como queda
    grava(aviso, "")
    fechar()
    subprocess.run(["bash", PASTA + "/lancador/lancar.sh", "--parar"])
    time.sleep(3)
    os.remove(aviso)


def registro(qual):
    if qual not in ("liga", "desliga"):
        fim("use: office365 registro liga|desliga")
    if aberto():
        fim("PARE: salve e feche o Office antes")
    falta = registrar([("HKCU\\" + COMUM + r"\Logging", "EnableLogging", int(qual == "liga"))])
    diz("RESULTADO: %s. Os arquivos ficam em %s/drive_c/users/*/AppData/Local/Temp/Diagnostics (podem conter dados seus; nao publique)" % ("FALTOU" if falta else "ok", P.replace(H, "~")))


def main():
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help", "ajuda"):
        diz(__doc__ % ())
        return
    cmd, resto = sys.argv[1], sys.argv[2:]
    if cmd in [a[0] for a in APPS]:
        carrega()
        abrir(cmd, resto)
    ap = argparse.ArgumentParser(prog="office365 " + cmd)
    if cmd in ("instalar", "ajustar"):
        for o in ("--idioma", "--odt", "--runner", "--prefixo"):
            ap.add_argument(o)
        ap.add_argument("--dpi", type=int, choices=(96, 120, 144, 168, 192))
        ap.add_argument("--fontes", choices=("tudo", "windows", "nao"))
        for o in ("--sem-conta", "--sem-menu", "--sem-padrao", "--aceito-termos"):
            ap.add_argument(o, action="store_true")
    elif cmd in ("fontes", "composicao", "registro"):
        ap.add_argument("qual")
    elif cmd not in ("conta", "ver", "parar"):
        fim("comando desconhecido: %s\n%s" % (cmd, __doc__ % ()))
    a = ap.parse_args(resto)
    carrega(a)
    if cmd in ("instalar", "ajustar"):
        {"instalar": instalar, "ajustar": ajustar}[cmd](a)
    elif cmd == "conta":
        conta()
        resumo("a conta esta guardada")
    elif cmd in ("fontes", "composicao", "registro"):
        if not instalado():
            fim("PARE: o Office nao esta instalado; use: office365 instalar")
        {"fontes": fontes, "composicao": composicao, "registro": registro}[cmd](a.qual)
    else:
        {"ver": ver, "parar": parar}[cmd]()


if __name__ == "__main__":
    main()
