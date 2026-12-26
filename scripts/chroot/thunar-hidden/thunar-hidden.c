/* Loaded only into Thunar: the pictures and system files that Windows creates by itself (names in thunar-hidden.list) are treated as
 * hidden files, as Windows does. Nothing is renamed, deleted or uploaded; Ctrl+H shows them. Build: build.sh (thunar-hidden.so)
 *
 * Thunar asks GLib for "standard::is-hidden" of each file; this answers yes for the names of the list and passes on everything else. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fnmatch.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct _GFileInfo GFileInfo;
typedef int gboolean;
extern const char *g_file_info_get_name(GFileInfo *info) __attribute__((weak));
extern gboolean g_file_info_has_attribute(GFileInfo *info, const char *attribute) __attribute__((weak));

#define LIST "/usr/local/share/tab-chroot/thunar-hidden.list"
#define OWN_LIST "/.config/tab-chroot/thunar-hidden.list" /* in the home: replaces the other one; empty = hide nothing */
#define MAX 100

static char *patterns[MAX]; /* a name that begins with ! is never hidden */
static int count;
static gboolean (*next)(GFileInfo *, const char *);

static void read_list(void)
{
    char path[4096], line[512];
    const char *home = getenv("HOME");
    FILE *f = NULL;
    if (home && snprintf(path, sizeof path, "%s%s", home, OWN_LIST) < (int)sizeof path)
        f = fopen(path, "re");
    if (!f && !(f = fopen(LIST, "re")))
        return;
    while (count < MAX && fgets(line, sizeof line, f)) {
        line[strcspn(line, "\r\n")] = 0;
        if (line[0] && line[0] != '#' && (patterns[count] = strdup(line)))
            count++;
    }
    fclose(f);
}

/* the programs that Thunar opens do not need this library */
static void leave_environment(void)
{
    Dl_info me;
    char *old = getenv("LD_PRELOAD"), *all, *out, *p, *save = NULL;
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

__attribute__((constructor)) static void start(void)
{
    next = (gboolean(*)(GFileInfo *, const char *))dlsym(RTLD_NEXT, "g_file_info_get_attribute_boolean");
    read_list();
    leave_environment();
}

__attribute__((visibility("default"))) gboolean g_file_info_get_attribute_boolean(GFileInfo *info, const char *attribute)
{
    gboolean answer = next ? next(info, attribute) : 0;
    const char *name;
    int i;
    if (!count || !info || !attribute || strcmp(attribute, "standard::is-hidden") || !g_file_info_get_name
        || !g_file_info_has_attribute || !g_file_info_has_attribute(info, "standard::name") || !(name = g_file_info_get_name(info)))
        return answer;
    for (i = 0; i < count; i++)
        if (!fnmatch(patterns[i] + (patterns[i][0] == '!'), name, FNM_CASEFOLD))
            return patterns[i][0] != '!';
    return answer;
}
