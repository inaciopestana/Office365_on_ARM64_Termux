/* every function with an address that no kernel accepts and nothing to transfer; and with something to transfer */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/uio.h>
#include <unistd.h>
#define BAD ((void *)(1UL << 54))
#define T(call, want) do { errno = 0; long got = (call); int e = errno; printf("  %-34s %s (%ld %s)\n", #call, got == (want) ? "ok" : "FAILED", got, e ? strerror(e) : ""); bad += got != (want); } while (0)
int main(int c, char **a) {
    int s[2], f, bad = 0; char b[16] = "", d[16] = ""; if (c > 1) { printf("LD_PRELOAD in the program: %s\n", getenv("LD_PRELOAD") ?: "(none)"); return 0; } (void)a;
    socketpair(AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK, 0, s); f = open("/tmp/ew.txt", O_RDWR | O_CREAT | O_TRUNC, 0600);
    struct iovec w[3] = {{"ab", 2}, {BAD, 0}, {"cd", 2}}, r[2] = {{BAD, 0}, {b, 4}}, z[1] = {{BAD, 0}}; struct msghdr m = {.msg_iov = w, .msg_iovlen = 3};
    T(write(s[0], BAD, 0), 0); T(send(s[0], BAD, 0, 0), 0); T(sendto(s[0], BAD, 0, 0, NULL, 0), 0); T(writev(s[0], z, 1), 0); T(writev(s[0], w, 3), 4); T(readv(s[1], r, 2), 4);
    T(memcmp(b, "abcd", 4), 0); T(sendmsg(s[0], &m, 0), 4); T(read(s[1], d, 16), 4); T(memcmp(d, "abcd", 4), 0); T(write(f, BAD, 0), 0); T(pwrite(f, BAD, 0, 0), 0); T(pwrite(f, "xyz", 3, 0), 3);
    T(pwritev(f, w, 3, 3), 4); T(pread(f, BAD, 0, 0), 0); T(pread(f, b, 7, 0), 7); T(memcmp(b, "xyzabcd", 7), 0); T(read(f, BAD, 0), 0); T(write(f, BAD, 1), -1); T(writev(s[0], w, -1), -1); T(w[1].iov_base == BAD, 1);
    printf("%d wrong\n", bad); return bad != 0; }
