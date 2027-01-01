/* file-dialog -- the file window of Ubuntu (GTK, the one of XFCE's programs, with the bookmarks of Thunar) for programs of Wine
 *
 * Soda starts it when a Windows program asks for its "Open" or "Save As" window (WINE_FILE_DIALOG holds its path), and the two talk while the window is
 * open, in lines of fields separated by tabs (\\, \t, \n and \r are escaped). GPL-3.0.
 *
 *   from Wine                                               to Wine
 *   mode open|save|folder, multiple, hidden, parent XID     ready PATH [same] | unsupported    after the first "folder"
 *   filter NAME PATTERNS, type N, name TEXT, ext EXTENSION  type N                     the type of file changed
 *   folder PATH PARSING-NAME                                folder PATH PARSING-NAME   another folder is shown
 *   controls ... end        title, buttons, extra controls  selection PATH...          other files are selected
 *   show                                                    clicked, toggled, selected, text, activating ID [VALUE]
 *   done                    the last event was handled      file PATH FOLDER-PARSING-NAME, accept ITEM | cancel
 *   ask NAME, message TEXT, accept, reject, close           answer 0|1
 *
 * A folder of OneDrive (docs/13) has a second name, the one of its place in the cloud: with it Office opens and saves there directly, with AutoSave and versions,
 * as when a document is opened from Thunar. "onedrive-folder cloud" says where the folder is and its address.
 */
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <gtk/gtk.h>
#include <gtk/gtkx.h>
#include <gdk/gdkx.h>
#include <gio/gunixinputstream.h>

/* the extension of Office that shows the cloud in the windows of Windows (docs/11) */
#define CLOUD_FOLDERS "::{12F0008F-2113-482A-80B3-FD5E91C12313}\\"
#define RESPONSE_DROPDOWN 1

enum { OPEN, SAVE, FOLDER };

static struct { gboolean multiple, hidden, shown, accepting, building, named; int mode, type; Window parent; char *name, *ext, *folder; } opt;
static GPtrArray *filters;                      /* GtkFileFilter, with "patterns" (GStrv, casefolded) */
static GtkWidget *dialog, *extra, *dropdown, *preview;
static GtkFileChooser *chooser;
static GString *controls;                       /* the block that is arriving */
static char *controls_shown;
static GQueue events = G_QUEUE_INIT;            /* what waits for its "done": strings; "menu ID" opens the menu then */
static guint busy_timer, selection_timer, folder_timer;
static GtkWidget *menu_to_open;
static char *sent_selection;

/* ---- texts of this program; the ones of the window come from GTK */
enum { T_OPEN, T_SAVE, T_SELECT, T_CANCEL, T_REPLACE_Q, T_REPLACE_W, T_REPLACE, T_BAD, T_CLOSE, T_COUNT };
static const char *const texts[][T_COUNT + 1] = {
    { "en", "_Open", "_Save", "_Select", "_Cancel", "“%s” already exists. Do you want to replace it?", "What is in it now will be lost.", "_Replace",
      "Windows programs do not accept a name with : * ? \" < > | \\, or with a dot or a space at the end. Change this name, or the one of its folder:\n\n%s", "_Close" },
    { "pt", "_Abrir", "_Salvar", "_Selecionar", "_Cancelar", "“%s” já existe. Quer substituir?", "O conteúdo atual será perdido.", "_Substituir",
      "Programas do Windows não aceitam um nome com : * ? \" < > | \\, nem com ponto ou espaço no fim. Mude este nome, ou o da pasta:\n\n%s", "_Fechar" },
    { "es", "_Abrir", "_Guardar", "_Seleccionar", "_Cancelar", "“%s” ya existe. ¿Quiere reemplazarlo?", "Se perderá su contenido actual.", "_Reemplazar",
      "Los programas de Windows no aceptan un nombre con : * ? \" < > | \\, ni con punto o espacio al final. Cambie este nombre, o el de la carpeta:\n\n%s", "_Cerrar" },
};
static const char *T(int which)
{
    const char *const *langs = g_get_language_names();
    for (; *langs; langs++)
        for (guint i = 0; i < G_N_ELEMENTS(texts); i++)
            if (g_str_has_prefix(*langs, texts[i][0]) && !g_ascii_isalpha((*langs)[2])) return texts[i][which + 1];
    return texts[0][which + 1];
}

/* ---- lines */
static void escape(GString *s, const char *v)
{
    for (; v && *v; v++)
        switch (*v)
        {
        case '\\': g_string_append(s, "\\\\"); break;
        case '\t': g_string_append(s, "\\t"); break;
        case '\n': g_string_append(s, "\\n"); break;
        case '\r': g_string_append(s, "\\r"); break;
        default: g_string_append_c(s, *v);
        }
}
static char *unescape(char *v)
{
    char *in = v, *out = v;
    for (; *in; in++)
    {
        if (*in != '\\' || !in[1]) { *out++ = *in; continue; }
        in++;
        *out++ = *in == 't' ? '\t' : *in == 'n' ? '\n' : *in == 'r' ? '\r' : *in;
    }
    *out = 0;
    return v;
}
/* FILE_DIALOG_LOG=/path/of/a/file notes when each thing happens, and if it was in the cloud, without any name */
static void note(const char *who, const char *what, gboolean cloud)
{
    static FILE *file;
    const char *path = getenv("FILE_DIALOG_LOG");
    gint64 t = g_get_real_time() / 1000;
    if (!path || (!file && !(file = fopen(path, "ae")))) return;
    fprintf(file, "%d %lld.%03d %s %.*s%s\n", (int)getpid(), (long long)(t / 1000), (int)(t % 1000), who, (int)strcspn(what, "\t"), what, cloud ? " cloud" : "");
    fflush(file);
}
static void sendv(const char *first, va_list args)
{
    GString *s = g_string_new(first);
    const char *v;
    gsize at = 0;

    while ((v = va_arg(args, const char *))) { g_string_append_c(s, '\t'); escape(s, v); }
    note("window:", first, strstr(s->str, "\t::{12F0008F-") != NULL);
    g_string_append_c(s, '\n');
    while (at < s->len)
    {
        gssize n = write(STDOUT_FILENO, s->str + at, s->len - at);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) exit(0);                    /* the program is gone */
        at += n;
    }
    g_string_free(s, TRUE);
}
static void G_GNUC_NULL_TERMINATED say(const char *first, ...)
{
    va_list args;
    va_start(args, first); sendv(first, args); va_end(args);
}

static void set_busy(gboolean busy)
{
    GdkWindow *w = gtk_widget_get_window(dialog);
    gtk_widget_set_sensitive(gtk_dialog_get_content_area(GTK_DIALOG(dialog)), !busy);
    if (w)
    {
        GdkCursor *c = busy ? gdk_cursor_new_from_name(gtk_widget_get_display(dialog), "wait") : NULL;
        gdk_window_set_cursor(w, c);
        if (c) g_object_unref(c);
    }
}
static gboolean on_busy(gpointer unused)
{
    busy_timer = 0;
    set_busy(TRUE);
    return G_SOURCE_REMOVE;
}
/* The program answers most events at once. Only if it takes long, or shows a window of its own, this one waits, visibly. */
static void G_GNUC_NULL_TERMINATED event(const char *first, ...)
{
    static char *sent;
    va_list args;
    if (opt.mode == SAVE && opt.shown)          /* the program can ask for the name at any event */
    {
        char *name = gtk_file_chooser_get_current_name(chooser);
        if (name && g_strcmp0(name, sent)) { g_free(sent); sent = g_strdup(name); say("name", name, NULL); }
        g_free(name);
    }
    g_queue_push_tail(&events, g_strdup(first));
    if (!busy_timer) busy_timer = g_timeout_add(400, on_busy, NULL);
    va_start(args, first); sendv(first, args); va_end(args);
}

/* ---- OneDrive */
static struct { gboolean known; char *root, *real, *address; GSubprocess *ask; } cloud;

static void cloud_ask(void)                     /* it answers while the window is being made */
{
    if (g_find_program_in_path("onedrive-folder"))
        cloud.ask = g_subprocess_new(G_SUBPROCESS_FLAGS_STDOUT_PIPE | G_SUBPROCESS_FLAGS_STDERR_SILENCE, NULL, "onedrive-folder", "cloud", NULL);
}
static void cloud_answer(void)
{
    char *out = NULL, **l;
    if (cloud.known) return;
    cloud.known = TRUE;
    if (!cloud.ask || !g_subprocess_communicate_utf8(cloud.ask, NULL, NULL, &out, NULL, NULL) || !g_subprocess_get_successful(cloud.ask) || !out) return;
    l = g_strsplit(out, "\n", 3);               /* the folder, and its address in the cloud, with a / at the end */
    if (l[0] && l[1] && l[0][0] == '/' && g_str_has_prefix(l[1], "https://"))
    {
        cloud.root = g_strdup(l[0]);
        cloud.real = realpath(l[0], NULL);
        cloud.address = g_strdup(l[1]);
    }
    g_strfreev(l); g_free(out);
}
static const char *under(const char *path, const char *root)
{
    size_t n = root ? strlen(root) : 0;
    if (!n || strncmp(path, root, n) || (path[n] && path[n] != '/')) return NULL;
    return path[n] ? path + n + 1 : path + n;
}
static const char *cloud_place(const char *path)        /* relative to the OneDrive folder, or NULL */
{
    const char *rel;
    cloud_answer();
    if (!cloud.address || !path) return NULL;
    return (rel = under(path, cloud.root)) ? rel : under(path, cloud.real);
}
static char *cloud_folder(const char *path)             /* the second name of a folder, or "" */
{
    const char *rel = cloud_place(path);
    char *e, *r;
    if (!rel || opt.mode == FOLDER) return g_strdup("");
    e = g_uri_escape_string(rel, "/", FALSE);
    r = g_strconcat(CLOUD_FOLDERS, cloud.address, e, NULL);
    g_free(e);
    return r;
}
static char *cloud_path(const char *url)                /* the folder here of an address in the cloud, or NULL */
{
    char *rel, *p;
    size_t n;
    cloud_answer();
    if (!cloud.address) return NULL;
    n = strlen(cloud.address) - 1;                      /* without its last / */
    if (g_ascii_strncasecmp(url, cloud.address, n) || (url[n] && url[n] != '/')) return NULL;
    if (!(rel = g_uri_unescape_string(url[n] ? url + n + 1 : "", NULL))) rel = g_strdup(url + n + 1);
    g_strchomp(rel);
    while (*rel && rel[strlen(rel) - 1] == '/') rel[strlen(rel) - 1] = 0;
    p = *rel ? g_build_filename(cloud.root, rel, NULL) : g_strdup(cloud.root);
    g_free(rel);
    return p;
}
static gboolean of_office(const char *ext)
{
    static const char *const types[] = { "doc", "docx", "docm", "dot", "dotx", "dotm", "xls", "xlsx", "xlsm", "xlsb", "ppt", "pptx", "pptm", "pps", "ppsx", "ppsm", NULL };
    for (int i = 0; ext && types[i]; i++) if (!g_ascii_strcasecmp(ext, types[i])) return TRUE;
    return FALSE;
}
static const char *extension(const char *path)
{
    const char *base = strrchr(path, '/'), *dot = strrchr(base ? base : path, '.');
    return dot ? dot + 1 : NULL;
}
static const char *type_extension(void)                 /* of the chosen type of file: "docx" for "*.docx" */
{
    char **p = opt.type < (int)filters->len ? g_object_get_data(g_ptr_array_index(filters, opt.type), "patterns") : NULL;
    return p && p[0] && g_str_has_prefix(p[0], "*.") && !strpbrk(p[0] + 2, "*?") ? p[0] + 2 : opt.ext;
}
/* The second name of the folder of a file, if Office should go to the cloud for it. Pictures and everything else go through the folder, like in any program */
static char *cloud_folder_of(const char *path)
{
    char *dir, *r, *out = NULL;
    if (!cloud_place(path)) return g_strdup("");
    if (opt.mode == SAVE)
    {
        if (!of_office(extension(path)) && !of_office(type_extension())) return g_strdup("");
    }
    else                                                /* "url" is empty if the cloud does not have the latest version of the file yet */
    {
        const char *argv[] = { "onedrive-folder", "url", path, NULL };
        gboolean ok = of_office(extension(path)) && g_spawn_sync(NULL, (char **)argv, NULL, G_SPAWN_SEARCH_PATH | G_SPAWN_STDERR_TO_DEV_NULL, NULL, NULL, &out, NULL, NULL, NULL)
                      && out && g_str_has_prefix(out, "https://");
        g_free(out);
        if (!ok) return g_strdup("");
    }
    dir = g_path_get_dirname(path);
    r = cloud_folder(dir);
    g_free(dir);
    return r;
}

/* ---- the controls that the program adds: the menu "Tools" of Office, check boxes, lists... */
static char *mnemonic(const char *label)                /* "&Tools" -> "_Tools" */
{
    GString *s = g_string_new(NULL);
    for (; *label; label++)
    {
        if (*label == '_') g_string_append(s, "__");
        else if (*label != '&') g_string_append_c(s, *label);
        else if (label[1] == '&') { g_string_append_c(s, '&'); label++; }
        else g_string_append_c(s, '_');
    }
    return g_string_free(s, FALSE);
}
static char *id_of(gpointer w) { return g_object_get_data(G_OBJECT(w), "id"); }
static void set_id(gpointer w, const char *id) { g_object_set_data_full(G_OBJECT(w), "id", g_strdup(id), g_free); }
static void flush_selection(void);

static void on_clicked(GtkWidget *w, gpointer unused) { if (!opt.building) event("clicked", id_of(w), NULL); }
static void on_toggled(GtkToggleButton *w, gpointer unused) { if (!opt.building) event("toggled", id_of(w), gtk_toggle_button_get_active(w) ? "1" : "0", NULL); }
static void on_radio(GtkToggleButton *w, char *item) { if (!opt.building && gtk_toggle_button_get_active(w)) event("selected", id_of(w), item, NULL); }
static void on_combo(GtkComboBox *w, gpointer unused) { if (!opt.building && gtk_combo_box_get_active_id(w)) event("selected", id_of(w), gtk_combo_box_get_active_id(w), NULL); }
static void on_text(GtkEditable *w, gpointer unused) { if (!opt.building) event("text", id_of(w), gtk_entry_get_text(GTK_ENTRY(w)), NULL); }
static void on_menu_item(GtkWidget *w, char *item) { event("selected", id_of(w), item, NULL); }
static void on_menu_button(GtkWidget *w, gpointer unused)       /* the program chooses what can be used in the menu when it is about to open */
{
    flush_selection();
    menu_to_open = w;
    event("activating", id_of(w), NULL);
}
static void on_accept_with(GtkWidget *w, char *item);

static void open_menu(GtkWidget *w)
{
    GtkWidget *menu = g_object_get_data(G_OBJECT(w), "menu");
    if (menu) gtk_menu_popup_at_widget(GTK_MENU(menu), w, GDK_GRAVITY_SOUTH_WEST, GDK_GRAVITY_NORTH_WEST, NULL);
}
static void free_name(gpointer data, GClosure *closure) { g_free(data); }

/* control ID TYPE STATE LABEL [VALUE], item ID STATE LABEL, group ... endgroup; STATE: 1 = can be used, 2 = visible */
static void build_controls(const char *block)
{
    char **lines = g_strsplit(block, "\n", -1), *title = NULL, *accept = NULL, *cancel = NULL;
    GtkWidget *box = extra, *now = NULL, *menu = NULL, *radio = NULL, *w;
    GList *old, *l;
    int kind = 0, seen = 0;
    char *value = NULL;

    opt.building = TRUE;
    old = gtk_container_get_children(GTK_CONTAINER(extra));
    for (l = old; l; l = l->next) gtk_widget_destroy(l->data);
    g_list_free(old);
    if (dropdown) gtk_widget_hide(dropdown);

    for (char **p = lines; *p; p++)
    {
        char **f = g_strsplit(*p, "\t", -1);
        int n = g_strv_length(f);
        if (!n) { g_strfreev(f); continue; }
        for (int i = 0; i < n; i++) unescape(f[i]);
        if (n == 2 && !strcmp(f[0], "title")) { g_free(title); title = g_strdup(f[1]); }
        else if (n == 2 && !strcmp(f[0], "accept")) { g_free(accept); accept = mnemonic(f[1]); }
        else if (n == 2 && !strcmp(f[0], "cancel")) { g_free(cancel); cancel = mnemonic(f[1]); }
        else if (!strcmp(f[0], "endgroup")) box = extra;
        else if (n >= 5 && !strcmp(f[0], "control"))
        {
            int state = atoi(f[3]);
            char *label = mnemonic(f[4]);
            now = menu = radio = NULL; kind = 0;
            g_free(value); value = g_strdup(n > 5 ? f[5] : "");
            if (!strcmp(f[2], "group"))
            {
                box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6);
                if (*f[4]) gtk_box_pack_start(GTK_BOX(box), gtk_label_new_with_mnemonic(label), FALSE, FALSE, 0);
                gtk_container_add(GTK_CONTAINER(extra), box);
                gtk_widget_show_all(box);
                gtk_widget_set_visible(box, (state & 2) != 0);
                g_free(label); g_strfreev(f);
                continue;
            }
            if (!strcmp(f[2], "dropdown"))      /* other ways to open, beside the button */
            {
                kind = 'd'; now = dropdown; seen = 0;
                menu = gtk_menu_new();
                g_object_set_data_full(G_OBJECT(now), "menu", g_object_ref_sink(menu), g_object_unref);
            }
            else if (!strcmp(f[2], "menu"))
            {
                kind = 'm';
                now = gtk_button_new();
                w = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 4);
                gtk_box_pack_start(GTK_BOX(w), gtk_label_new_with_mnemonic(label), FALSE, FALSE, 0);
                gtk_box_pack_start(GTK_BOX(w), gtk_image_new_from_icon_name("pan-down-symbolic", GTK_ICON_SIZE_BUTTON), FALSE, FALSE, 0);
                gtk_container_add(GTK_CONTAINER(now), w);
                menu = gtk_menu_new();
                gtk_menu_attach_to_widget(GTK_MENU(menu), now, NULL);
                g_object_set_data(G_OBJECT(now), "menu", menu);
                g_signal_connect(now, "clicked", G_CALLBACK(on_menu_button), NULL);
            }
            else if (!strcmp(f[2], "button")) { now = gtk_button_new_with_mnemonic(label); g_signal_connect(now, "clicked", G_CALLBACK(on_clicked), NULL); }
            else if (!strcmp(f[2], "check"))
            {
                now = gtk_check_button_new_with_mnemonic(label);
                gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(now), !strcmp(value, "1"));
                g_signal_connect(now, "toggled", G_CALLBACK(on_toggled), NULL);
            }
            else if (!strcmp(f[2], "edit"))
            {
                now = gtk_entry_new();
                gtk_entry_set_text(GTK_ENTRY(now), value);
                g_signal_connect(now, "changed", G_CALLBACK(on_text), NULL);
            }
            else if (!strcmp(f[2], "combo")) { kind = 'c'; now = gtk_combo_box_text_new(); g_signal_connect(now, "changed", G_CALLBACK(on_combo), NULL); }
            else if (!strcmp(f[2], "radio")) { kind = 'r'; now = gtk_box_new(GTK_ORIENTATION_VERTICAL, 2); }
            else if (!strcmp(f[2], "separator")) now = gtk_separator_new(GTK_ORIENTATION_VERTICAL);
            else now = gtk_label_new_with_mnemonic(label);
            if (kind != 'd')
            {
                if (box != extra) gtk_box_pack_start(GTK_BOX(box), now, FALSE, FALSE, 0); else gtk_container_add(GTK_CONTAINER(extra), now);
                gtk_widget_show_all(now);
                gtk_widget_set_visible(now, (state & 2) != 0);
                gtk_widget_set_valign(now, GTK_ALIGN_CENTER);
            }
            gtk_widget_set_sensitive(now, (state & 1) != 0);
            set_id(now, f[1]);
            g_free(label);
        }
        else if (n >= 4 && !strcmp(f[0], "item") && now)
        {
            int state = atoi(f[2]);
            char *label = mnemonic(f[3]);
            if (kind == 'm' || kind == 'd')
            {
                w = gtk_menu_item_new_with_mnemonic(label);
                gtk_widget_set_sensitive(w, (state & 1) != 0);
                gtk_widget_set_visible(w, (state & 2) != 0);
                gtk_menu_shell_append(GTK_MENU_SHELL(menu), w);
                set_id(w, id_of(now));
                g_signal_connect_data(w, "activate", G_CALLBACK(kind == 'd' ? on_accept_with : on_menu_item), g_strdup(f[1]), free_name, 0);
                if (kind == 'd' && (state & 2) && ++seen == 2) gtk_widget_show_all(dropdown);
                if (kind == 'd' && (state & 3) == 3 && seen == 1) { g_free(accept); accept = g_strdup(label); }        /* the first one is the button itself */
            }
            else if (kind == 'c' && (state & 2))
            {
                gtk_combo_box_text_append(GTK_COMBO_BOX_TEXT(now), f[1], f[3]);
                if (!strcmp(f[1], value)) gtk_combo_box_set_active_id(GTK_COMBO_BOX(now), value);
            }
            else if (kind == 'r')
            {
                w = gtk_radio_button_new_with_mnemonic_from_widget(GTK_RADIO_BUTTON(radio), label);
                radio = w;
                set_id(w, id_of(now));
                gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(w), !strcmp(f[1], value));
                gtk_widget_set_sensitive(w, (state & 1) != 0);
                gtk_widget_set_visible(w, (state & 2) != 0);
                gtk_box_pack_start(GTK_BOX(now), w, FALSE, FALSE, 0);
                g_signal_connect_data(w, "toggled", G_CALLBACK(on_radio), g_strdup(f[1]), free_name, 0);
            }
            g_free(label);
        }
        g_strfreev(f);
    }
    if (title && *title) gtk_window_set_title(GTK_WINDOW(dialog), title);
    if ((w = gtk_dialog_get_widget_for_response(GTK_DIALOG(dialog), GTK_RESPONSE_ACCEPT)))
        gtk_button_set_label(GTK_BUTTON(w), accept && *accept ? accept : T(opt.mode == SAVE ? T_SAVE : opt.mode == FOLDER ? T_SELECT : T_OPEN));
    if ((w = gtk_dialog_get_widget_for_response(GTK_DIALOG(dialog), GTK_RESPONSE_CANCEL))) gtk_button_set_label(GTK_BUTTON(w), cancel && *cancel ? cancel : T(T_CANCEL));
    g_free(title); g_free(accept); g_free(cancel); g_free(value);
    g_strfreev(lines);
    opt.building = FALSE;
}

/* ---- the window */
static gboolean filter_file(const GtkFileFilterInfo *info, gpointer filter)     /* as in Windows: no difference between capital and small letters, "*.*" is everything */
{
    char **p = g_object_get_data(G_OBJECT(filter), "patterns"), *name;
    gboolean ok = FALSE;
    if (!info->display_name) return FALSE;
    name = g_utf8_casefold(info->display_name, -1);
    for (; *p && !ok; p++) ok = !strcmp(*p, "*.*") || g_pattern_match_simple(*p, name);
    g_free(name);
    return ok;
}
static void add_filter(const char *name, const char *patterns)
{
    GtkFileFilter *filter = gtk_file_filter_new();
    char **p = g_strsplit(patterns, ";", -1);
    for (int i = 0; p[i]; i++) { char *c = g_utf8_casefold(g_strstrip(p[i]), -1); g_free(p[i]); p[i] = c; }
    g_object_set_data_full(G_OBJECT(filter), "patterns", p, (GDestroyNotify)g_strfreev);
    if (g_utf8_strlen(name, -1) > 70)           /* "All Word documents (*.docx; *.docm; ...)" would make the window as wide as the screen */
    {
        char *cut = g_utf8_substring(name, 0, 68), *s = g_strconcat(cut, "…", NULL);
        gtk_file_filter_set_name(filter, s);
        g_free(cut); g_free(s);
    }
    else gtk_file_filter_set_name(filter, name);
    gtk_file_filter_add_custom(filter, GTK_FILE_FILTER_DISPLAY_NAME, filter_file, filter, NULL);
    g_ptr_array_add(filters, g_object_ref_sink(filter));
}
static void on_filter(GObject *object, GParamSpec *spec, gpointer unused)
{
    GtkFileFilter *f = gtk_file_chooser_get_filter(chooser);
    guint i;
    char n[16];
    if (opt.building || !g_ptr_array_find(filters, f, &i) || (int)i == opt.type) return;
    opt.type = i;
    g_snprintf(n, sizeof(n), "%u", i);
    event("type", n, NULL);                     /* Wine changes the extension of the name */
}
static gboolean send_folder(gpointer unused)
{
    char *path = gtk_file_chooser_get_current_folder(chooser);
    folder_timer = 0;
    if (path && g_strcmp0(path, opt.folder))
    {
        char *name = cloud_folder(path);
        g_free(opt.folder); opt.folder = g_strdup(path);
        event("folder", path, name, NULL);
        g_free(name);
    }
    g_free(path);
    return G_SOURCE_REMOVE;
}
static void on_folder(GtkFileChooser *c, gpointer unused)
{
    if (folder_timer) g_source_remove(folder_timer);
    folder_timer = opt.shown ? g_timeout_add(150, send_folder, NULL) : 0;
}
static gboolean send_selection(gpointer unused)
{
    GSList *files = gtk_file_chooser_get_filenames(chooser), *l;
    GString *s = g_string_new("selection");
    selection_timer = 0;
    for (l = files; l; l = l->next)
        if (opt.mode == FOLDER || !g_file_test(l->data, G_FILE_TEST_IS_DIR)) { g_string_append_c(s, '\t'); escape(s, l->data); }
    g_slist_free_full(files, g_free);
    if (g_strcmp0(s->str, sent_selection))
    {
        g_free(sent_selection); sent_selection = g_strdup(s->str);
        event(s->str, NULL);
    }
    g_string_free(s, TRUE);
    return G_SOURCE_REMOVE;
}
static void on_selection(GtkFileChooser *c, gpointer unused)
{
    GdkEvent *by_hand = gtk_get_current_event();
    if (by_hand) { opt.named = FALSE; gdk_event_free(by_hand); }
    if (opt.mode == SAVE || !opt.shown || opt.accepting) return;        /* there the name says it */
    if (selection_timer) g_source_remove(selection_timer);
    selection_timer = g_timeout_add(120, send_selection, NULL);
}
static void flush_selection(void)
{
    if (selection_timer) { g_source_remove(selection_timer); send_selection(NULL); }
}
static void on_preview(GtkFileChooser *c, gpointer unused)
{
    char *file = gtk_file_chooser_get_preview_filename(c);
    GdkPixbuf *p = NULL, *turned;
    struct stat st;
    /* only of files that are here: of the ones in the cloud it would download them */
    if (file && !cloud_place(file) && !stat(file, &st) && S_ISREG(st.st_mode) && st.st_size < 40 << 20)
        p = gdk_pixbuf_new_from_file_at_scale(file, 280, 280, TRUE, NULL);
    if (p && (turned = gdk_pixbuf_apply_embedded_orientation(p))) { g_object_unref(p); p = turned; }
    gtk_image_set_from_pixbuf(GTK_IMAGE(preview), p);
    gtk_file_chooser_set_preview_widget_active(c, p != NULL);
    if (p) g_object_unref(p);
    g_free(file);
}
static int ask(GtkMessageType type, const char *title, const char *more, const char *yes)
{
    GtkWidget *d = gtk_message_dialog_new(GTK_WINDOW(dialog), GTK_DIALOG_MODAL | GTK_DIALOG_DESTROY_WITH_PARENT, type, GTK_BUTTONS_NONE, "%s", title);
    int r;
    if (more) gtk_message_dialog_format_secondary_text(GTK_MESSAGE_DIALOG(d), "%s", more);
    gtk_dialog_add_button(GTK_DIALOG(d), yes ? T(T_CANCEL) : T(T_CLOSE), GTK_RESPONSE_CANCEL);
    if (yes)
    {
        gtk_style_context_add_class(gtk_widget_get_style_context(gtk_dialog_add_button(GTK_DIALOG(d), yes, GTK_RESPONSE_ACCEPT)), "destructive-action");
        gtk_dialog_set_default_response(GTK_DIALOG(d), GTK_RESPONSE_CANCEL);
    }
    r = gtk_dialog_run(GTK_DIALOG(d));
    gtk_widget_destroy(d);
    return r == GTK_RESPONSE_ACCEPT;
}
static gboolean good_name(const char *path)     /* for Windows */
{
    gboolean ok = TRUE;
    char **parts = g_strsplit(path, "/", -1);
    for (char **p = parts; *p && ok; p++)
    {
        size_t n = strlen(*p);
        ok = !strpbrk(*p, ":*?\"<>|\\");
        if (n && ((*p)[n - 1] == ' ' || (*p)[n - 1] == '.') && strcmp(*p, ".") && strcmp(*p, "..") && !(opt.mode == SAVE && !p[1])) ok = FALSE;
        for (const char *c = *p; *c && ok; c++) ok = (unsigned char)*c >= 32;
    }
    g_strfreev(parts);
    return ok;
}
static void accept(const char *item)
{
    GSList *files = gtk_file_chooser_get_filenames(chooser), *l;
    if (!files || opt.accepting) { g_slist_free_full(files, g_free); return; }
    for (l = files; l; l = l->next)
        if (!good_name(l->data))
        {
            char *name = g_filename_display_name(l->data), *s = g_strdup_printf(T(T_BAD), name);
            ask(GTK_MESSAGE_ERROR, s, NULL, NULL);
            g_free(name); g_free(s);
            g_slist_free_full(files, g_free);
            return;
        }
    opt.accepting = TRUE;
    set_busy(TRUE);
    while (gtk_events_pending()) gtk_main_iteration();
    for (l = files; l; l = l->next)
    {
        char *folder = cloud_folder_of(l->data);
        say("file", l->data, folder, NULL);
        g_free(folder);
    }
    say("accept", item, NULL);
    g_slist_free_full(files, g_free);
}
static void on_accept_with(GtkWidget *w, char *item) { accept(item); }
static void on_response(GtkDialog *d, int response, gpointer unused)
{
    if (response == GTK_RESPONSE_ACCEPT) accept("");
    else if (response == RESPONSE_DROPDOWN) on_menu_button(dropdown, NULL);
    else if (!opt.accepting) { opt.accepting = TRUE; say("cancel", NULL); }
}
static gboolean accept_when_loaded(gpointer tries)      /* the program pressed its button; the folder may not be there yet */
{
    GSList *files;
    if (!dialog || opt.accepting) return G_SOURCE_REMOVE;
    if (opt.mode == OPEN && opt.named && opt.folder)    /* with the name that it gave: GTK may have selected another file, and Wine can complete the extension */
    {
        char *path = g_build_filename(opt.folder, opt.name, NULL), *folder = cloud_folder_of(path);
        opt.accepting = TRUE;
        set_busy(TRUE);
        say("file", path, folder, NULL);
        say("accept", "", NULL);
        g_free(path); g_free(folder);
        return G_SOURCE_REMOVE;
    }
    if ((files = gtk_file_chooser_get_filenames(chooser))) gtk_dialog_response(GTK_DIALOG(dialog), GTK_RESPONSE_ACCEPT);
    else if (GPOINTER_TO_INT(tries) < 20) g_timeout_add(100, accept_when_loaded, GINT_TO_POINTER(GPOINTER_TO_INT(tries) + 1));
    g_slist_free_full(files, g_free);
    return G_SOURCE_REMOVE;
}
static gboolean on_delete(GtkWidget *w, GdkEvent *e, gpointer unused) { return TRUE; }  /* Wine closes it */

/* What GTK keeps for this window (GSETTINGS_BACKEND below): only the first choices, and a size that does not fit the screen any more */
static void first_choices(void)
{
    GSettings *settings = g_settings_new("org.gtk.Settings.FileChooser");
    GdkDisplay *display = gdk_display_get_default();
    GdkWindow *parent = opt.parent ? gdk_x11_window_foreign_new_for_display(display, opt.parent) : NULL;
    GdkMonitor *m = parent ? gdk_display_get_monitor_at_window(display, parent) : gdk_display_get_primary_monitor(display);
    GdkRectangle area = { 0, 0, 1280, 800 };
    GVariant *v;
    int x, y, w, h;

    if (!(v = g_settings_get_user_value(settings, "sort-directories-first"))) g_settings_set_boolean(settings, "sort-directories-first", TRUE);    /* like Thunar */
    else g_variant_unref(v);
    if (m || (m = gdk_display_get_monitor(display, 0))) gdk_monitor_get_workarea(m, &area);
    g_settings_get(settings, "window-size", "(ii)", &w, &h);
    g_settings_get(settings, "window-position", "(ii)", &x, &y);
    if (w <= 0 || w > area.width || h > area.height)    /* alone it would fill the tablet */
        g_settings_set(settings, "window-size", "(ii)", area.width * 5 / 8, area.height * 2 / 3);
    if (x < 0 || y < 0) g_settings_set(settings, "window-position", "(ii)", 0, 0);      /* GTK does not use it, but without it the size is ignored */
    if (parent) g_object_unref(parent);
    g_object_unref(settings);
}
static void create_window(void)
{
    static const GtkFileChooserAction actions[] = { GTK_FILE_CHOOSER_ACTION_OPEN, GTK_FILE_CHOOSER_ACTION_SAVE, GTK_FILE_CHOOSER_ACTION_SELECT_FOLDER };
    GdkDisplay *display = gdk_display_get_default();
    XClassHint hint = { NULL, NULL };
    gboolean pictures = FALSE;

    if (opt.parent)                             /* the window belongs to the one of the program, also in the taskbar */
    {
        gdk_x11_display_error_trap_push(display);
        if (XGetClassHint(GDK_DISPLAY_XDISPLAY(display), opt.parent, &hint) && hint.res_name && hint.res_class) { g_set_prgname(hint.res_name); gdk_set_program_class(hint.res_class); }
        gdk_x11_display_error_trap_pop_ignored(display);
    }
    first_choices();
    dialog = gtk_file_chooser_dialog_new(T(opt.mode == SAVE ? T_SAVE : opt.mode == FOLDER ? T_SELECT : T_OPEN), NULL, actions[opt.mode],
                                         T(T_CANCEL), GTK_RESPONSE_CANCEL, T(opt.mode == SAVE ? T_SAVE : opt.mode == FOLDER ? T_SELECT : T_OPEN), GTK_RESPONSE_ACCEPT, NULL);
    gtk_window_set_title(GTK_WINDOW(dialog), g_strdelimit(g_strdup(gtk_window_get_title(GTK_WINDOW(dialog))), "_", ' '));
    chooser = GTK_FILE_CHOOSER(dialog);
    gtk_dialog_set_default_response(GTK_DIALOG(dialog), GTK_RESPONSE_ACCEPT);
    gtk_window_set_icon_name(GTK_WINDOW(dialog), opt.mode == SAVE ? "document-save-as" : "document-open");
    gtk_window_set_skip_taskbar_hint(GTK_WINDOW(dialog), opt.parent != 0);
    gtk_file_chooser_set_local_only(chooser, TRUE);
    gtk_file_chooser_set_select_multiple(chooser, opt.multiple && opt.mode == OPEN);
    gtk_file_chooser_set_create_folders(chooser, opt.mode != OPEN);
    if (opt.hidden) gtk_file_chooser_set_show_hidden(chooser, TRUE);
    if (opt.mode != FOLDER)
        for (guint i = 0; i < filters->len; i++)
        {
            char **p = g_object_get_data(g_ptr_array_index(filters, i), "patterns");
            gtk_file_chooser_add_filter(chooser, g_ptr_array_index(filters, i));
            for (; *p; p++) pictures |= !strcmp(*p, "*.png") || !strcmp(*p, "*.jpg");
        }
    if (opt.mode == OPEN)
    {
        dropdown = gtk_button_new_from_icon_name("pan-down-symbolic", GTK_ICON_SIZE_BUTTON);
        gtk_dialog_add_action_widget(GTK_DIALOG(dialog), dropdown, RESPONSE_DROPDOWN);
        if (GTK_IS_BUTTON_BOX(gtk_widget_get_parent(dropdown))) gtk_button_box_set_child_non_homogeneous(GTK_BUTTON_BOX(gtk_widget_get_parent(dropdown)), dropdown, TRUE);
        if (pictures)
        {
            preview = gtk_image_new();
            gtk_widget_show(preview);
            gtk_file_chooser_set_preview_widget(chooser, preview);
            g_signal_connect(chooser, "update-preview", G_CALLBACK(on_preview), NULL);
        }
    }
    extra = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12);
    gtk_widget_show(extra);
    gtk_file_chooser_set_extra_widget(chooser, extra);

    g_signal_connect(chooser, "notify::filter", G_CALLBACK(on_filter), NULL);
    g_signal_connect(chooser, "current-folder-changed", G_CALLBACK(on_folder), NULL);
    g_signal_connect(chooser, "selection-changed", G_CALLBACK(on_selection), NULL);
    g_signal_connect(dialog, "response", G_CALLBACK(on_response), NULL);
    g_signal_connect(dialog, "delete-event", G_CALLBACK(on_delete), NULL);
}
static void set_type(int n)
{
    if (n < 0 || n >= (int)filters->len || opt.mode == FOLDER) return;
    opt.type = n;
    if (!chooser) return;
    opt.building = TRUE;
    gtk_file_chooser_set_filter(chooser, g_ptr_array_index(filters, n));
    opt.building = FALSE;
}
static void set_name(void)
{
    if (!chooser || !opt.name) return;
    if (opt.mode == SAVE) gtk_file_chooser_set_current_name(chooser, opt.name);
    else if (*opt.name && opt.folder && !strpbrk(opt.name, "*?\""))
    {
        char *p = g_build_filename(opt.folder, opt.name, NULL);
        if (g_file_test(p, G_FILE_TEST_EXISTS)) gtk_file_chooser_set_filename(chooser, p);
        g_free(p);
    }
}
static gboolean on_first_draw(GtkWidget *w, cairo_t *cr, gpointer unused)
{
    note("window:", "drawn", FALSE);
    g_signal_handlers_disconnect_by_func(w, on_first_draw, unused);
    return FALSE;
}
static void show(void)
{
    GdkWindow *parent = NULL;
    GdkDisplay *display = gdk_display_get_default();
    if (!dialog) create_window();
    set_type(opt.type);
    if (opt.folder) gtk_file_chooser_set_current_folder(chooser, opt.folder);
    set_name();
    if (controls_shown) build_controls(controls_shown);
    gtk_widget_realize(dialog);
    if (opt.parent && (parent = gdk_x11_window_foreign_new_for_display(display, opt.parent)))
    {
        GdkRectangle p, area;
        int w, h;

        /* over the window of the program: xfwm4 alone would choose the monitor where the pointer is */
        gdk_window_set_transient_for(gtk_widget_get_window(dialog), parent);
        gdk_window_get_frame_extents(parent, &p);
        gdk_monitor_get_workarea(gdk_display_get_monitor_at_window(display, parent), &area);
        gtk_window_get_size(GTK_WINDOW(dialog), &w, &h);
        gtk_window_move(GTK_WINDOW(dialog), CLAMP(p.x + (p.width - w) / 2, area.x, MAX(area.x, area.x + area.width - w)),
                        CLAMP(p.y + (p.height - h) / 2, area.y, MAX(area.y, area.y + area.height - h - 40)));
    }
    gdk_window_set_modal_hint(gtk_widget_get_window(dialog), TRUE);
    g_signal_connect_after(dialog, "draw", G_CALLBACK(on_first_draw), NULL);
    gtk_window_present_with_time(GTK_WINDOW(dialog), gdk_x11_get_server_time(gtk_widget_get_window(dialog)));
    opt.shown = TRUE;
}

/* ---- what Wine says */
static void on_done(void)
{
    char *e = g_queue_pop_head(&events);
    if (!g_queue_is_empty(&events)) { g_free(e); return; }
    if (busy_timer) { g_source_remove(busy_timer); busy_timer = 0; }
    else if (!opt.accepting) { set_busy(FALSE); gtk_window_present(GTK_WINDOW(dialog)); }
    if (menu_to_open && !g_strcmp0(e, "activating"))
    {
        GtkWidget *w = menu_to_open;            /* the controls may have been made again */
        menu_to_open = NULL;
        if (GTK_IS_WIDGET(w)) open_menu(w);
    }
    g_free(e);
}
static void on_line(char *line)
{
    char **f = g_strsplit(line, "\t", -1);
    int n = g_strv_length(f);
    if (controls)
    {
        if (strcmp(line, "end")) { g_string_append(controls, line); g_string_append_c(controls, '\n'); }
        else
        {
            char *old = menu_to_open ? g_strdup(id_of(menu_to_open)) : NULL;
            g_free(controls_shown);
            controls_shown = g_string_free(controls, FALSE);
            controls = NULL;
            if (dialog)
            {
                build_controls(controls_shown);
                if (old && menu_to_open != dropdown)    /* the menu that waits: the new one with the same number */
                {
                    GList *all = gtk_container_get_children(GTK_CONTAINER(extra)), *l;
                    menu_to_open = NULL;
                    for (l = all; l; l = l->next) if (!g_strcmp0(id_of(l->data), old)) menu_to_open = l->data;
                    g_list_free(all);
                }
            }
            g_free(old);
        }
        g_strfreev(f);
        return;
    }
    if (!n) { g_strfreev(f); return; }
    for (int i = 0; i < n; i++) unescape(f[i]);
    note("program:", f[0], !strcmp(f[0], "folder") && n > 2 && *f[2]);
    if (!strcmp(f[0], "mode") && n > 1) opt.mode = !strcmp(f[1], "save") ? SAVE : !strcmp(f[1], "folder") ? FOLDER : OPEN;
    else if (!strcmp(f[0], "multiple")) opt.multiple = TRUE;
    else if (!strcmp(f[0], "hidden")) opt.hidden = TRUE;
    else if (!strcmp(f[0], "parent") && n > 1) opt.parent = strtoul(f[1], NULL, 10);
    else if (!strcmp(f[0], "filter") && n > 2) add_filter(f[1], f[2]);
    else if (!strcmp(f[0], "type") && n > 1) set_type(atoi(f[1]));
    else if (!strcmp(f[0], "ext") && n > 1) { g_free(opt.ext); opt.ext = g_strdup(f[1]); }
    else if (!strcmp(f[0], "name") && n > 1) { g_free(opt.name); opt.name = g_strdup(f[1]); opt.named = *f[1]; if (opt.shown) set_name(); }
    else if (!strcmp(f[0], "folder") && n > 2)
    {
        char *path = *f[2] ? cloud_path(f[2]) : NULL, *real = NULL;
        const char *rel;
        if (!*f[2] && *f[1] && (real = realpath(f[1], NULL)))   /* C:\users\...\Documents is a link to the one of Ubuntu */
            path = (rel = cloud_place(real)) ? g_build_filename(cloud.root, rel, NULL) : g_strdup(real);
        if (path && g_file_test(path, G_FILE_TEST_IS_DIR))
        {
            g_free(opt.folder); opt.folder = g_strdup(path);
            if (opt.shown) gtk_file_chooser_set_current_folder(chooser, path);
            else say("ready", opt.folder, "same", NULL);
        }
        else if (!opt.shown)
        {
            if (*f[2]) { say("unsupported", NULL); exit(0); }   /* a place in the cloud that is not here: the window of Wine shows it */
            opt.folder = g_strdup(g_get_home_dir());
            say("ready", opt.folder, NULL);
        }
        g_free(path); free(real);
    }
    else if (!strcmp(f[0], "controls")) controls = g_string_new(NULL);
    else if (!strcmp(f[0], "show")) show();
    else if (!strcmp(f[0], "done")) on_done();
    else if (!strcmp(f[0], "accept")) g_timeout_add(100, accept_when_loaded, GINT_TO_POINTER(0));
    else if (!strcmp(f[0], "reject")) { opt.accepting = FALSE; if (dialog) { set_busy(FALSE); gtk_window_present(GTK_WINDOW(dialog)); } }
    else if (!strcmp(f[0], "ask") && n > 1)
    {
        char *s = g_strdup_printf(T(T_REPLACE_Q), f[1]);
        say("answer", ask(GTK_MESSAGE_QUESTION, s, T(T_REPLACE_W), T(T_REPLACE)) ? "1" : "0", NULL);
        g_free(s);
    }
    else if (!strcmp(f[0], "message") && n > 1) { ask(GTK_MESSAGE_ERROR, f[1], NULL, NULL); say("answer", "1", NULL); }
    else if (!strcmp(f[0], "close")) exit(0);
    g_strfreev(f);
}
static void on_input(GObject *source, GAsyncResult *result, gpointer unused)
{
    GDataInputStream *in = G_DATA_INPUT_STREAM(source);
    char *line = g_data_input_stream_read_line_finish_utf8(in, result, NULL, NULL);
    if (!line) exit(0);                         /* the program is gone */
    g_data_input_stream_read_line_async(in, G_PRIORITY_DEFAULT, NULL, on_input, NULL);  /* first: a line can open a window that waits for others */
    on_line(line);
    g_free(line);
}

int main(int argc, char **argv)
{
    GInputStream *in;

    note("window:", "started", FALSE);
    /* the choices of this window (size, order, columns) in a file, without the dconf service; and never through the desktop portal */
    g_setenv("GSETTINGS_BACKEND", "keyfile", TRUE);
    g_setenv("GTK_USE_PORTAL", "0", TRUE);
    g_unsetenv("LD_PRELOAD");
    if (chdir(g_get_home_dir())) {}             /* the current folder would be one more place in the list at the left */
    gdk_set_allowed_backends("x11");
    cloud_ask();
    if (!gtk_init_check(&argc, &argv)) return 1;        /* Wine shows its own window then */
    filters = g_ptr_array_new();
    in = g_unix_input_stream_new(STDIN_FILENO, FALSE);
    g_data_input_stream_read_line_async(g_data_input_stream_new(in), G_PRIORITY_DEFAULT, NULL, on_input, NULL);
    gtk_main();
    return 0;
}
