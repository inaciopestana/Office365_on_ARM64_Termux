/* Loaded only into xfwm4, the window manager of XFCE: whole icons in the title bars.
 *
 * Programs that do not give an icon to their windows (RStudio, Inkscape) get the one that the icon theme has under their name. xfwm4 asks the theme for
 * the size that fits in the title bar (44 pixels at 150%), but takes what comes: themes have drawings of fixed sizes and may answer with a larger one
 * (96 pixels, in Papirus). xfwm4 does not reduce it, it cuts it. With one more flag GTK gives it with the size that was asked for.
 * Build: build.sh (xfwm4-icons.so) */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>

#define FORCE_SIZE (1 << 4) /* GTK_ICON_LOOKUP_FORCE_SIZE */

__attribute__((visibility("default"))) void *gtk_icon_theme_load_icon(void *theme, const char *name, int size, int flags, void **error)
{
    static void *(*real)(void *, const char *, int, int, void **);
    if (!real)
        real = (void *(*)(void *, const char *, int, int, void **))dlsym(RTLD_NEXT, "gtk_icon_theme_load_icon");
    return real(theme, name, size, flags | FORCE_SIZE, error);
}

/* the programs that xfwm4 opens do not need this */
__attribute__((constructor)) static void start(void)
{
    Dl_info me;
    char *old = getenv("LD_PRELOAD"), *all, *out, *q, *save = NULL;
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
