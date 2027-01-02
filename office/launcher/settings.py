#!/usr/bin/env python3
"""The window "Office settings" ("Configurações do Office"): each option is a command of office365.py, and this only shows and calls them (docs/10)."""
import os, subprocess, sys, threading
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
import office365 as o
import gi
gi.require_version("Gdk", "3.0"); gi.require_version("Gtk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango

# command, kind or list of values, "needs Office closed"; the texts are in TEXT, in the same order
OPTIONS = (("ready", "check", False),
           ("file-window", "check", False), ("double-click", "check", False),
           ("scale", ("100", "125", "150", "175", "200"), True), ("smooth-letters", "check", True), ("cloud-fonts", ("all", "windows", "none"), False),
           ("soda", ("newest", "previous"), True), ("controllers", "check", True), ("log", "check", True))
VALUES = {"file-window": ("wine", "ubuntu")}      # the others: off, on
EN = {
    "title": "Office settings", "opening": "Opening", "files": "Files", "look": "Appearance", "advanced": "Advanced",
    "ready": ("Keep Office ready, so that it opens sooner", "Wine and the service of Office stay on, waiting for the next app. They take about 360 MB of memory."),
    "file-window": ("Open and save in the file window of Ubuntu", "With the bookmarks of the file manager. Without this, the window of Wine."),
    "double-click": ("Open doc, xls and ppt files with Office", "The program of the double click on these files."),
    "scale": ("Size of letters and buttons", ""), "scale=": ("100%", "125%", "150%", "175%", "200%"),
    "smooth-letters": ("Smooth letters in menus and boxes", "Without this, they have color fringes, as in old Windows."),
    "cloud-fonts": ("Cloud fonts", "Downloaded once, in the background. Changing this does not delete the ones that are already here."),
    "cloud-fonts=": ("All (about 1.5 GB)", "Only those of Windows 10", "Do not download"),
    "soda": ("Version of Soda, the Wine of Office", "To go back if an update made something worse. The next opening takes about 1 minute more."),
    "soda=": ("Newest", "Previous"),
    "controllers": ("Look for game controllers", "Office has no use for them, and Wine would spend some battery on it all the time."),
    "log": ("Detailed log of Office", "Only to find the cause of a problem. The files may have your data."),
    "open": "Close Word, Excel and PowerPoint to change the options in grey.", "working": "Applying…", "done": "Done.", "next": "Done. It counts from the next app that you open.",
    "failed": "It did not work: %s", "none": "Office is not installed yet."}
PT = {
    "title": "Configurações do Office", "opening": "Abertura", "files": "Arquivos", "look": "Aparência", "advanced": "Avançado",
    "ready": ("Deixar o Office pronto, para abrir mais rápido", "O Wine e o serviço do Office ficam ligados, esperando o próximo app. Usam cerca de 360 MB de memória."),
    "file-window": ("Abrir e salvar na janela de arquivos do Ubuntu", "Com os favoritos do gerenciador de arquivos. Sem isto, usa a janela do Wine."),
    "double-click": ("Abrir arquivos doc, xls e ppt com o Office", "O programa do clique duplo nesses arquivos."),
    "scale": ("Tamanho das letras e dos botões", ""), "scale=": ("100%", "125%", "150%", "175%", "200%"),
    "smooth-letters": ("Letras suaves nos menus e nas caixas", "Sem isto, ficam com as bordas coloridas do Windows antigo."),
    "cloud-fonts": ("Fontes da nuvem", "Baixadas uma vez, em segundo plano. Mudar aqui não apaga as que já foram baixadas."),
    "cloud-fonts=": ("Todas (cerca de 1,5 GB)", "Só as do Windows 10", "Não baixar"),
    "soda": ("Versão do Soda, o Wine do Office", "Para voltar atrás se uma atualização piorar algo. A abertura seguinte demora cerca de 1 minuto a mais."),
    "soda=": ("Mais nova", "Anterior"),
    "controllers": ("Procurar controles de videogame", "O Office não usa, e o Wine gastaria um pouco de bateria com isso o tempo todo."),
    "log": ("Registro detalhado do Office", "Só para achar a causa de um problema. Os arquivos podem ter dados seus."),
    "open": "Feche o Word, o Excel e o PowerPoint para mudar as opções em cinza.", "working": "Aplicando…", "done": "Pronto.", "next": "Pronto. Vale a partir do próximo app que você abrir.",
    "failed": "Não deu certo: %s", "none": "O Office ainda não está instalado."}
GROUPS = {"ready": "opening", "file-window": "files", "scale": "look", "soda": "advanced"}


class Window(Gtk.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title=T["title"], icon_name="preferences-system", window_position=Gtk.WindowPosition.CENTER)
        self.job = self.filling = False
        self.said = ""
        self.rows = {}
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, border_width=18, spacing=4)
        for name, kind, closed in OPTIONS:
            if name in GROUPS:
                title = self.label("<b>%s</b>" % T[GROUPS[name]], markup=True)
                title.set_margin_top(0 if name == "ready" else 14)
                box.pack_start(title, False, False, 4)
            box.pack_start(self.row(name, kind), False, False, 4)
        scroll = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER)
        scroll.add(box)
        self.spin, self.text = Gtk.Spinner(), self.label("", wrap=True)
        bottom = Gtk.Box(spacing=8, margin_start=18, margin_end=18, margin_top=10, margin_bottom=12)
        bottom.pack_start(self.spin, False, False, 0)
        bottom.pack_start(self.text, True, True, 0)
        whole = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        whole.pack_start(scroll, True, True, 0)
        whole.pack_start(Gtk.Separator(), False, False, 0)
        whole.pack_start(bottom, False, False, 0)
        self.add(whole)
        self.connect("delete-event", lambda *_: bool(self.job))      # not in the middle of a change
        whole.show_all()
        self.spin.hide()
        self.fill()
        # as wide as about 65 letters, and as high as what is inside, if it fits on the screen
        width = int(600 * max(96, self.get_screen().get_resolution()) / 96)
        self.set_default_size(width, int(min(self.room(), box.get_preferred_height_for_width(width)[1] + bottom.get_preferred_height()[1] + 30)))
        self.show()
        GLib.timeout_add_seconds(2, self.watch)

    def room(self):
        m = Gdk.Display.get_default().get_primary_monitor() or Gdk.Display.get_default().get_monitor(0)
        return max(300, m.get_workarea().height - 90) if m else 600

    def label(self, text, markup=False, dim=False, wrap=False):
        x = Gtk.Label(xalign=0, wrap=wrap, wrap_mode=Pango.WrapMode.WORD_CHAR, max_width_chars=58 if wrap else -1)
        x.set_markup(text) if markup else x.set_text(text)
        if dim:
            x.get_style_context().add_class("dim-label")
        return x

    def row(self, name, kind):
        title, about = T[name]
        texts = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1)
        texts.pack_start(self.label(title, wrap=True), False, False, 0)
        if about:
            texts.pack_start(self.label(about, dim=True, wrap=True), False, False, 0)
        if kind == "check":
            w = r = Gtk.CheckButton()      # the whole text is part of the box to mark
            texts.set_margin_start(6)
            w.add(texts)
            w.connect("toggled", lambda _: self.changed(name, VALUES.get(name, ("off", "on"))[w.get_active()]))
        else:
            w, r = Gtk.ComboBoxText(valign=Gtk.Align.CENTER), Gtk.Box(spacing=12)
            for value, text in zip(kind, T[name + "="]):
                w.append(value, text)
            w.connect("changed", lambda _: self.changed(name, w.get_active_id()))
            texts.set_valign(Gtk.Align.CENTER)
            r.pack_start(texts, True, True, 0)
            r.pack_end(w, False, False, 0)
        self.rows[name] = (w, r)
        return r

    def fill(self):
        """Shows what is in use now, whoever changed it"""
        o.load()
        s, self.filling = o.state(), True
        for name, (w, r) in self.rows.items():
            w.set_active(s[name]) if isinstance(w, Gtk.CheckButton) else w.set_active_id(s[name])
        self.rows["soda"][1].set_visible(s["soda"] == "previous" or s["soda"] == "newest" and s["soda-there"])      # with nothing to go back to, or a Soda of the person's own, there is nothing to choose
        self.filling = False
        self.allow()

    def allow(self):
        self.open = o.is_open()
        for name, kind, closed in OPTIONS:
            self.rows[name][1].set_sensitive(not self.job and not (closed and self.open))
        if not self.job:
            self.text.set_text(self.said or (T["open"] if self.open else ""))

    def watch(self):
        if not self.job and o.is_open() != self.open:
            self.said = ""
            self.allow()
        return True

    def changed(self, name, value):
        if self.filling or self.job or not value:
            return
        self.job = True
        self.said = ""
        self.allow()
        self.text.set_text(T["working"])
        self.spin.show()
        self.spin.start()
        threading.Thread(target=self.work, args=(name, value), daemon=True).start()

    def work(self, name, value):
        r = subprocess.run([sys.executable, o.DIR + "/office365.py", name, value], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
        GLib.idle_add(self.ended, r.returncode, (r.stdout.strip().splitlines() or [""])[-1])

    def ended(self, code, last):
        self.job = False
        self.spin.stop()
        self.spin.hide()
        if code or "MISSING" in last:
            self.said = T["failed"] % last
        else:
            self.said = T["next" if self.open else "done"]
        self.fill()      # also undoes the mark of a change that did not work


def start(app):
    if app.get_active_window():
        return app.get_active_window().present()
    if not o.installed():
        d = Gtk.MessageDialog(application=app, message_type=Gtk.MessageType.INFO, buttons=Gtk.ButtonsType.CLOSE, text=T["none"])
        d.connect("response", lambda *_: d.destroy())
        return d.show()
    Window(app)


o.load()
T = PT if o.C["language"].startswith("pt") else EN
GLib.set_prgname("office365-settings")
Gdk.set_program_class("office365-settings")
app = Gtk.Application(application_id="io.github.inaciopestana.office365.settings", flags=Gio.ApplicationFlags.FLAGS_NONE)
app.connect("activate", start)
sys.exit(app.run(None))
