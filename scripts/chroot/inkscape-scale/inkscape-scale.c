/* Loaded only into Inkscape: all its icons follow one scale (ICON_SCALE, in percent; 100 = as they come).
 *
 * GTK 3 enlarges a program as a whole only by 2, 3... For 125% or 150% there is only the size of the text, and Inkscape's icons stay at 16 pixels: its
 * own settings enlarge the ones of the toolbars, but not the ones of the menus, panels, tabs and status bar. Here:
 *  - the toolbars get their size multiplied, so that Inkscape's settings still work, on top of this;
 *  - every other image or list icon that asks for one of GTK's sizes (menu, button...) gets the same size, enlarged;
 *  - the marks that the theme draws (arrows, check boxes, and the space that the menus keep for them) are enlarged by a style sheet of a few lines.
 * Build: build.sh (inkscape-scale.so) */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>
#include <gtk/gtk.h>

#pragma GCC diagnostic ignored "-Wdeprecated-declarations" /* gtk_icon_size_register: GTK 3 has nothing newer for this */
#define EXPORT __attribute__((visibility("default")))
#define LAST GTK_ICON_SIZE_DIALOG
#define DONE "tab-chroot-scaled"

static int percent = 100;
static GtkIconSize ours[LAST + 1]; /* our enlarged twin of each of GTK's sizes */
static void (*real_pixel_size)(GtkImage *, gint);
static gboolean (*real_lookup)(GtkIconSize, gint *, gint *);

static int scaled(int size) { return size > 0 ? (size * percent + 50) / 100 : size; }

/* the programs that Inkscape opens (its extensions, for example) do not need this */
__attribute__((constructor)) static void start(void)
{
    Dl_info me;
    const char *p = getenv("ICON_SCALE");
    char *old = getenv("LD_PRELOAD"), *all, *out, *q, *save = NULL;
    if (p && atoi(p) >= 50 && atoi(p) <= 400)
        percent = atoi(p);
    unsetenv("ICON_SCALE");
    if (!old || !dladdr((void *)start, &me) || !(all = strdup(old)) || !(out = calloc(1, strlen(old) + 1)))
        return;
    for (q = strtok_r(all, ": ", &save); q; q = strtok_r(NULL, ": ", &save))
        if (strcmp(q, me.dli_fname))
            strcat(strcat(out, *out ? ":" : ""), q);
    if (*out)
        setenv("LD_PRELOAD", out, 1);
    else
        unsetenv("LD_PRELOAD");
    free(all);
    free(out);
}

/* what Inkscape itself asks */
EXPORT gboolean gtk_icon_size_lookup(GtkIconSize size, gint *width, gint *height)
{
    if (!real_lookup)
        real_lookup = (gboolean (*)(GtkIconSize, gint *, gint *))dlsym(RTLD_NEXT, "gtk_icon_size_lookup");
    return real_lookup(size > 0 && size <= LAST && ours[size] ? ours[size] : size, width, height);
}
EXPORT void gtk_image_set_pixel_size(GtkImage *image, gint size)
{
    if (!real_pixel_size)
        real_pixel_size = (void (*)(GtkImage *, gint))dlsym(RTLD_NEXT, "gtk_image_set_pixel_size");
    g_object_set_data(G_OBJECT(image), DONE, GINT_TO_POINTER(1));
    real_pixel_size(image, scaled(size));
}

/* what GTK draws: before an image or a list icon is measured or drawn, its size becomes the enlarged one */
static void enlarge(GtkWidget *w)
{
    gint size = 0, pixels = -1;
    g_object_get(w, "icon-size", &size, "pixel-size", &pixels, NULL);
    if (size > 0 && size <= LAST && ours[size])
        g_object_set(w, "icon-size", (gint)ours[size], NULL);
    /* a size in pixels that did not come through the function above: GTK's own menus (16) and the panels that come from files */
    if (pixels > 0 && !g_object_get_data(G_OBJECT(w), DONE))
        gtk_image_set_pixel_size(GTK_IMAGE(w), pixels);
}
static void cell_size(gpointer cell)
{
    guint size = 0;
    g_object_get(cell, "stock-size", &size, NULL);
    if (size > 0 && size <= LAST && ours[size])
        g_object_set(cell, "stock-size", (guint)ours[size], NULL);
}

static GtkWidgetClass image;
static void image_style(GtkWidget *w) { enlarge(w); image.style_updated(w); }
static void image_width(GtkWidget *w, gint *min, gint *natural) { enlarge(w); image.get_preferred_width(w, min, natural); }
static void image_height(GtkWidget *w, gint *min, gint *natural) { enlarge(w); image.get_preferred_height(w, min, natural); }

static GtkCellRendererClass cell;
static void cell_width(GtkCellRenderer *c, GtkWidget *w, gint *min, gint *natural) { cell_size(c); cell.get_preferred_width(c, w, min, natural); }
static void cell_height(GtkCellRenderer *c, GtkWidget *w, gint *min, gint *natural) { cell_size(c); cell.get_preferred_height(c, w, min, natural); }
static void cell_render(GtkCellRenderer *c, cairo_t *cr, GtkWidget *w, const GdkRectangle *a, const GdkRectangle *b, GtkCellRendererState s) { cell_size(c); cell.render(c, cr, w, a, b, s); }

/* above the theme, which Inkscape loads again with the priority of its own style, and below the person's user.css */
static gboolean theme_marks(gpointer unused)
{
    GdkScreen *screen = gdk_screen_get_default();
    GtkCssProvider *css;
    char *text;
    int a = scaled(16), b = scaled(14);
    (void)unused;
    if (!screen)
        return G_SOURCE_REMOVE;
    text = g_strdup_printf("arrow, expander, treeview.view.expander { min-width: %dpx; min-height: %dpx; -gtk-icon-style: symbolic; }\n"
                           "check, radio { min-width: %dpx; min-height: %dpx; }\n"
                           "menuitem check, menuitem radio { min-width: %dpx; min-height: %dpx; }\n", a, a, b, b, a, a);
    css = gtk_css_provider_new();
    gtk_css_provider_load_from_data(css, text, -1, NULL);
    gtk_style_context_add_provider_for_screen(screen, GTK_STYLE_PROVIDER(css), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION + 1);
    g_object_unref(css);
    g_free(text);
    return G_SOURCE_REMOVE;
}

/* gtkmm asks for this type while it starts, before any image exists */
EXPORT GType gtk_image_get_type(void)
{
    static GType (*real)(void);
    static int done;
    GType type;
    if (!real)
        real = (GType (*)(void))dlsym(RTLD_NEXT, "gtk_image_get_type");
    type = real();
    if (!done && percent != 100) {
        static const char *names[LAST + 1] = {NULL, "x-menu", "x-small", "x-large", "x-button", "x-dnd", "x-dialog"};
        GtkWidgetClass *w;
        GtkCellRendererClass *r;
        int i, x, y;
        done = 1;
        for (i = 1; i <= LAST; i++)
            if (gtk_icon_size_lookup(i, &x, &y))
                ours[i] = gtk_icon_size_register(names[i], scaled(x), scaled(y));
        w = g_type_class_ref(type);
        image = *w;
        w->style_updated = image_style;
        w->get_preferred_width = image_width;
        w->get_preferred_height = image_height;
        r = g_type_class_ref(gtk_cell_renderer_pixbuf_get_type());
        cell = *r;
        r->get_preferred_width = cell_width;
        r->get_preferred_height = cell_height;
        r->render = cell_render;
        g_timeout_add(0, theme_marks, NULL);
    }
    return type;
}
