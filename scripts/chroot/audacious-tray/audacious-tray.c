/* Loaded only into Audacious (GTK interface), for its icon in the tray:
 *  - the icon themes have a small drawing with wide margins for the tray, so it came out smaller than the ones of other programs. Here it is the
 *    icon of the program, without its margins, in the exact size that the panel gives it;
 *  - beside it, a button that plays or pauses the music with one click, and shows which of the two it does;
 *  - a song opened from the file manager starts Audacious in the tray, without its window. Opened by itself, from the menu, it shows the window.
 * All of it is there while the "Status Icon" plugin of Audacious is on; the last one also needs its option "Close to the system tray".
 * Build: build.sh (audacious-tray.so) */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <gtk/gtk.h>

#pragma GCC diagnostic ignored "-Wdeprecated-declarations" /* GtkStatusIcon is what Audacious uses */

static void (*toggle)(void); /* functions of Audacious itself */
static gboolean (*is_playing)(void), (*is_paused)(void);
static GtkStatusIcon *button, *main_icon;
static int arguments, files; /* of the command line */

/* the programs that Audacious opens do not need this library */
__attribute__((constructor)) static void leave_environment(int argc, char **argv)
{
    Dl_info me;
    char *old = getenv("LD_PRELOAD"), *all, *out, *p, *save = NULL;
    int i;
    arguments = argc - 1;
    for (i = 1; i < argc; i++)
        files += argv[i][0] != '-';
    if (!old || !dladdr((void *)leave_environment, &me) || !me.dli_fname || !(all = strdup(old)))
        return;
    if ((out = calloc(1, strlen(old) + 1))) {
        for (p = strtok_r(all, ": ", &save); p; p = strtok_r(NULL, ": ", &save))
            if (strcmp(p, me.dli_fname)) {
                if (*out)
                    strcat(out, ":");
                strcat(out, p);
            }
        if (*out)
            setenv("LD_PRELOAD", out, 1);
        else
            unsetenv("LD_PRELOAD");
        free(out);
    }
    free(all);
}

static void text_color(GdkRGBA *c) /* of the theme, for the drawing of the button */
{
    GtkWidget *w = gtk_window_new(GTK_WINDOW_POPUP);
    if (!gtk_style_context_lookup_color(gtk_widget_get_style_context(w), "theme_fg_color", c))
        gdk_rgba_parse(c, "#eeeeec");
    gtk_widget_destroy(w);
}

/* the drawing without its transparent margins, as large as fits in the box */
static GdkPixbuf *fit(GdkPixbuf *p, int box)
{
    int w = gdk_pixbuf_get_width(p), h = gdk_pixbuf_get_height(p), n = gdk_pixbuf_get_n_channels(p), stride = gdk_pixbuf_get_rowstride(p);
    int x, y, x0 = w, y0 = h, x1 = -1, y1 = -1;
    const guchar *d = gdk_pixbuf_get_pixels(p);
    GdkPixbuf *part, *out;
    double k;
    if (!gdk_pixbuf_get_has_alpha(p))
        return g_object_ref(p);
    for (y = 0; y < h; y++)
        for (x = 0; x < w; x++)
            if (d[y * stride + x * n + 3] > 40) {
                x0 = MIN(x0, x), x1 = MAX(x1, x);
                y0 = MIN(y0, y), y1 = MAX(y1, y);
            }
    if (x1 < x0)
        return g_object_ref(p);
    w = x1 - x0 + 1, h = y1 - y0 + 1;
    k = (double)box / MAX(w, h);
    part = gdk_pixbuf_new_subpixbuf(p, x0, y0, w, h);
    out = gdk_pixbuf_scale_simple(part, MAX(1, (int)(w * k + 0.5)), MAX(1, (int)(h * k + 0.5)), GDK_INTERP_BILINEAR);
    g_object_unref(part);
    return out;
}

static void draw(GtkStatusIcon *icon)
{
    const char *name = g_object_get_data(G_OBJECT(icon), "tab-name");
    int size = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(icon), "tab-size"));
    GtkIconInfo *info;
    GdkPixbuf *picture = NULL, *fitted;
    GdkRGBA color;
    if (!name || size < 8 || !(info = gtk_icon_theme_lookup_icon(gtk_icon_theme_get_default(), name, size * 2, GTK_ICON_LOOKUP_FORCE_SIZE)))
        return;
    if (gtk_icon_info_is_symbolic(info)) {
        text_color(&color);
        picture = gtk_icon_info_load_symbolic(info, &color, NULL, NULL, NULL, NULL, NULL);
    } else
        picture = gtk_icon_info_load_icon(info, NULL);
    if (picture && (fitted = fit(picture, icon == button ? size * 2 / 3 : size - 2))) {
        gtk_status_icon_set_from_pixbuf(icon, fitted);
        g_object_unref(fitted);
    }
    g_clear_object(&picture);
    g_object_unref(info);
}

static gboolean new_size(GtkStatusIcon *icon, int size, gpointer unused)
{
    (void)unused;
    g_object_set_data(G_OBJECT(icon), "tab-size", GINT_TO_POINTER(size));
    draw(icon);
    return TRUE;
}

static void exact(GtkStatusIcon *icon, const char *name)
{
    g_object_set_data_full(G_OBJECT(icon), "tab-name", g_strdup(name), g_free);
    g_signal_connect(icon, "size-changed", G_CALLBACK(new_size), NULL);
    g_signal_connect_object(gtk_icon_theme_get_default(), "changed", G_CALLBACK(draw), icon, G_CONNECT_SWAPPED);
}

static gboolean refresh(gpointer unused)
{
    gboolean sounding = button && (is_playing() & 1) && !(is_paused() & 1);
    (void)unused;
    if (button) {
        g_object_set_data_full(G_OBJECT(button), "tab-name", g_strdup(sounding ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"), g_free);
        gtk_status_icon_set_tooltip_text(button, sounding ? "Pause" : "Play");
        draw(button);
    }
    return G_SOURCE_REMOVE;
}

/* a moment later: between two songs it would blink */
static void changed(void *data, void *user)
{
    (void)data, (void)user;
    g_timeout_add(150, refresh, NULL);
}

static gboolean pressed(GtkStatusIcon *icon, GdkEventButton *event, gpointer unused)
{
    (void)icon, (void)unused;
    if (event->type != GDK_BUTTON_PRESS || event->button != 1)
        return FALSE;
    toggle();
    changed(NULL, NULL);
    return TRUE;
}

static void main_icon_gone(gpointer unused, GObject *icon)
{
    (void)unused, (void)icon;
    g_clear_object(&button);
}

static gboolean add_button(gpointer icon)
{
    static const char *moments[] = {"playback begin", "playback ready", "playback pause", "playback unpause", "playback end", "playback stop"};
    static void (*listen)(const char *, void (*)(void *, void *), void *);
    unsigned i;
    /* the names of C++ functions; if a later Audacious changes them, there is only no button */
    toggle = (void (*)(void))dlsym(RTLD_DEFAULT, "_Z19aud_drct_play_pausev");
    is_playing = (gboolean(*)(void))dlsym(RTLD_DEFAULT, "_Z20aud_drct_get_playingv");
    is_paused = (gboolean(*)(void))dlsym(RTLD_DEFAULT, "_Z19aud_drct_get_pausedv");
    if (!button && toggle && is_playing && is_paused) {
        button = gtk_status_icon_new();
        gtk_status_icon_set_name(button, "audacious-play-pause");
        gtk_status_icon_set_title(button, "Audacious play-pause");
        exact(button, "media-playback-start-symbolic");
        gtk_status_icon_set_from_icon_name(button, "media-playback-start-symbolic");
        g_signal_connect(button, "button-press-event", G_CALLBACK(pressed), NULL);
        g_object_weak_ref(G_OBJECT(icon), main_icon_gone, NULL);
        if (!listen && (listen = (void (*)(const char *, void (*)(void *, void *), void *))dlsym(RTLD_DEFAULT, "_Z14hook_associatePKcPFvPvS1_ES1_")))
            for (i = 0; i < G_N_ELEMENTS(moments); i++)
                listen(moments[i], changed, NULL);
        refresh(NULL);
    }
    g_object_unref(icon);
    return G_SOURCE_REMOVE;
}

__attribute__((visibility("default"))) GtkStatusIcon *gtk_status_icon_new_from_icon_name(const char *name)
{
    static GtkStatusIcon *(*next)(const char *);
    GtkStatusIcon *icon;
    if (!next)
        next = (GtkStatusIcon * (*)(const char *))dlsym(RTLD_NEXT, "gtk_status_icon_new_from_icon_name");
    icon = next(name);
    if (icon && name && !strncmp(name, "audacious", 9)) {
        main_icon = icon;
        g_object_add_weak_pointer(G_OBJECT(icon), (gpointer *)&main_icon);
        exact(icon, gtk_icon_theme_has_icon(gtk_icon_theme_get_default(), "audacious") ? "audacious" : name);
        g_idle_add(add_button, g_object_ref(icon));
    }
    return icon;
}

/* without a tray in the panel there would be no way to reach the window */
static gboolean reachable(gpointer show_window)
{
    if (!main_icon || !gtk_status_icon_is_embedded(main_icon))
        ((void (*)(bool))show_window)(true);
    return G_SOURCE_REMOVE;
}

/* Audacious remembers whether its window was hidden the last time; here the way it is opened decides */
static void window_or_tray(void)
{
    bool (*get)(const char *, const char *) = (bool (*)(const char *, const char *))dlsym(RTLD_DEFAULT, "_Z12aud_get_boolPKcS0_");
    void (*set)(const char *, const char *, bool) = (void (*)(const char *, const char *, bool))dlsym(RTLD_DEFAULT, "_Z12aud_set_boolPKcS0_b");
    int (*interface)(void) = (int (*)(void))dlsym(RTLD_DEFAULT, "_Z21aud_get_mainloop_typev");
    void *(*plugin)(const char *) = (void *(*)(const char *))dlsym(RTLD_DEFAULT, "_Z26aud_plugin_lookup_basenamePKc"), *p;
    bool (*enabled)(void *) = (bool (*)(void *))dlsym(RTLD_DEFAULT, "_Z22aud_plugin_get_enabledP12PluginHandle");
    void *show = dlsym(RTLD_DEFAULT, "_Z11aud_ui_showb");
    if (!get || !set || !interface || !plugin || !enabled || !show || interface() != 0 /* GTK */)
        return;
    if (arguments && !files)
        return; /* only options: Audacious' own way */
    if (files && (p = plugin("statusicon")) && enabled(p) && get("statusicon", "close_to_tray")) {
        set(NULL, "show_interface", false);
        g_timeout_add_seconds(4, reachable, show);
    } else
        set(NULL, "show_interface", true);
}

/* aud_run() of Audacious: its settings are loaded, its interface is not there yet */
__attribute__((visibility("default"))) void _Z7aud_runv(void)
{
    void (*next)(void) = (void (*)(void))dlsym(RTLD_NEXT, "_Z7aud_runv");
    window_or_tray();
    next();
}
