/* Loaded only into Inkscape: its icons follow one scale (ICON_SCALE, in percent; 100 = as they come).
 *
 * GTK 3 enlarges a program as a whole only by 2, 3... For 125% or 150% there is only the size of the text, and Inkscape's icons stay at 16 pixels: its
 * own settings enlarge the ones of the toolbars, but not the ones of the menus, panels, tabs and status bar. Here every size that Inkscape or GTK asks
 * for is multiplied. Inkscape's settings still work, on top of this. Build: build.sh (inkscape-scale.so) */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>

typedef int gboolean, gint, GtkIconSize;
typedef struct _GtkImage GtkImage;
typedef struct _GtkSettings GtkSettings;
#define EXPORT __attribute__((visibility("default")))
static int percent = 100;

static int scaled(int size) { return size > 0 ? (size * percent + 50) / 100 : size; }

/* the programs that Inkscape opens (its extensions, for example) do not need this */
__attribute__((constructor)) static void start(void)
{
    Dl_info me;
    const char *p = getenv("ICON_SCALE");
    char *old = getenv("LD_PRELOAD"), *all, *out, *q, *save = NULL;
    if (p && atoi(p) >= 50 && atoi(p) <= 400)
        percent = atoi(p);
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

EXPORT gboolean gtk_icon_size_lookup(GtkIconSize size, gint *width, gint *height)
{
    static gboolean (*real)(GtkIconSize, gint *, gint *);
    gboolean ok;
    if (!real)
        real = (gboolean (*)(GtkIconSize, gint *, gint *))dlsym(RTLD_NEXT, "gtk_icon_size_lookup");
    ok = real(size, width, height);
    if (ok && width)
        *width = scaled(*width);
    if (ok && height)
        *height = scaled(*height);
    return ok;
}

EXPORT void gtk_image_set_pixel_size(GtkImage *image, gint size)
{
    static void (*real)(GtkImage *, gint);
    if (!real)
        real = (void (*)(GtkImage *, gint))dlsym(RTLD_NEXT, "gtk_image_set_pixel_size");
    real(image, scaled(size));
}
