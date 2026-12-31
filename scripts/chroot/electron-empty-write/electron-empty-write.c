/* Loaded only into Electron programs that need it (RStudio), on ARM64 kernels with 39-bit addresses, the usual ones of Android.
 *
 * Electron 42 to 44 give every empty buffer an address that is outside of what such a kernel accepts, and it refuses to read or write there even
 * when there is nothing to read or write: "Error: write EFAULT", in a window, in the middle of starting. It is a defect of Electron (V8), still open:
 * https://github.com/electron/electron/issues/54742
 * With nothing to transfer the address does not matter, so here it becomes NULL, which every kernel accepts. The rest passes unchanged.
 * Build: build.sh (electron-empty-write.so) */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <limits.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/uio.h>
#include <unistd.h>

/* The programs opened by this one do not need it, except another copy of itself: Electron's own files are beside it */
__attribute__((constructor)) static void leave_environment(void)
{
    static const char pak[] = "/chrome_100_percent.pak";
    char path[PATH_MAX + sizeof pak], *end, *old = getenv("LD_PRELOAD"), *all, *out, *p, *save = NULL;
    ssize_t n = readlink("/proc/self/exe", path, PATH_MAX);
    Dl_info me;
    if (!old || n <= 0)
        return;
    path[n] = 0;
    if ((end = strrchr(path, '/')) && memcpy(end, pak, sizeof pak) && !access(path, F_OK))
        return;
    if (!dladdr((void *)leave_environment, &me) || !(all = strdup(old)) || !(out = calloc(1, strlen(old) + 1)))
        return;
    for (p = strtok_r(all, ": ", &save); p; p = strtok_r(NULL, ": ", &save))
        if (strcmp(p, me.dli_fname))
            strcat(strcat(out, *out ? ":" : ""), p);
    if (*out)
        setenv("LD_PRELOAD", out, 1);
    else
        unsetenv("LD_PRELOAD");
    free(all);
    free(out);
}

/* the real function: looked up when the library is loaded, because a write can also come between fork and exec, where looking up is not safe */
#define REAL(name) \
    static __typeof__(name) *real_##name; \
    __attribute__((constructor)) static void find_##name(void) { real_##name = (__typeof__(name) *)dlsym(RTLD_NEXT, #name); } \
    static __typeof__(name) *found_##name(void) { if (!real_##name) find_##name(); return real_##name; }
#define EXPORT __attribute__((visibility("default")))

/* a list of pieces: a copy with the empty ones at NULL, or the same list if there are none */
static const struct iovec *pieces(const struct iovec *v, size_t n, struct iovec *copy)
{
    size_t i, empty = 0;
    if (!v || n > IOV_MAX)
        return v;
    for (i = 0; i < n; i++)
        empty += !v[i].iov_len;
    if (!empty)
        return v;
    for (i = 0; i < n; i++) {
        copy[i] = v[i];
        if (!v[i].iov_len)
            copy[i].iov_base = NULL;
    }
    return copy;
}
#define ROOM(n) struct iovec copy[(n) > 0 && (n) <= IOV_MAX ? (n) : 1]

#define PLAIN(name, params, args) \
    REAL(name) EXPORT ssize_t name params { if (!n) b = NULL; return found_##name() args; }
#define LIST(name, params, args) \
    REAL(name) EXPORT ssize_t name params { ROOM(n); v = pieces(v, n < 0 ? IOV_MAX + 1 : (size_t)n, copy); return found_##name() args; }

PLAIN(write, (int fd, const void *b, size_t n), (fd, b, n))
PLAIN(read, (int fd, void *b, size_t n), (fd, b, n))
PLAIN(pwrite, (int fd, const void *b, size_t n, off_t o), (fd, b, n, o))
PLAIN(pread, (int fd, void *b, size_t n, off_t o), (fd, b, n, o))
PLAIN(pwrite64, (int fd, const void *b, size_t n, off64_t o), (fd, b, n, o))
PLAIN(pread64, (int fd, void *b, size_t n, off64_t o), (fd, b, n, o))
PLAIN(send, (int fd, const void *b, size_t n, int f), (fd, b, n, f))
PLAIN(recv, (int fd, void *b, size_t n, int f), (fd, b, n, f))
LIST(writev, (int fd, const struct iovec *v, int n), (fd, v, n))
LIST(readv, (int fd, const struct iovec *v, int n), (fd, v, n))
LIST(pwritev, (int fd, const struct iovec *v, int n, off_t o), (fd, v, n, o))
LIST(preadv, (int fd, const struct iovec *v, int n, off_t o), (fd, v, n, o))
LIST(pwritev64, (int fd, const struct iovec *v, int n, off64_t o), (fd, v, n, o))
LIST(preadv64, (int fd, const struct iovec *v, int n, off64_t o), (fd, v, n, o))

REAL(sendto)
EXPORT ssize_t sendto(int fd, const void *b, size_t n, int f, const struct sockaddr *to, socklen_t size)
{
    return found_sendto()(fd, n ? b : NULL, n, f, to, size);
}
REAL(sendmsg)
EXPORT ssize_t sendmsg(int fd, const struct msghdr *m, int f)
{
    struct msghdr own;
    ROOM(m ? m->msg_iovlen : 0);
    if (m) {
        const struct iovec *v = pieces(m->msg_iov, m->msg_iovlen, copy);
        if (v != m->msg_iov) {
            own = *m;
            own.msg_iov = (struct iovec *)v;
            m = &own;
        }
    }
    return found_sendmsg()(fd, m, f);
}
