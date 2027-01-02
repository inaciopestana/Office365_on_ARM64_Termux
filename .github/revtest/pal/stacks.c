/* stacks.exe PROGRAM.EXE SECONDS OUT.TXT [all] -- where each thread of a program is, many times per second (test only, ARM64).
 * It reads the chain of frames (x29) of the other program. Nothing is changed in it; no data is written down, only module+offset. */
#include <windows.h>
#include <tlhelp32.h>
#include <stdio.h>
#include <string.h>
#define MAXF 40
#ifdef __x86_64__   /* only to try it on a PC */
#define Pc Rip
#define Fp Rbp
#define Lr Rip
#endif
typedef struct { ULONG64 base, end; char name[40]; } MOD;
static MOD mods[600]; static int nmods;
static char *seen[20000]; static int nseen;
static FILE *out;

static void modules(DWORD pid)
{
    MODULEENTRY32W m = {sizeof(m)}; HANDLE s = CreateToolhelp32Snapshot(TH32CS_SNAPMODULE, pid); int n = 0;
    if (s == INVALID_HANDLE_VALUE) return;
    if (Module32FirstW(s, &m)) do { mods[n].base = (ULONG64)m.modBaseAddr; mods[n].end = mods[n].base + m.modBaseSize; WideCharToMultiByte(CP_ACP, 0, m.szModule, -1, mods[n].name, 40, 0, 0); mods[n].name[39] = 0; n++; } while (n < 600 && Module32NextW(s, &m));
    nmods = n; CloseHandle(s);
}
static int where(char *o, ULONG64 a)
{
    int i; for (i = 0; i < nmods; i++) if (a >= mods[i].base && a < mods[i].end) return sprintf(o, " %s+%llx", mods[i].name, a - mods[i].base);
    return sprintf(o, " ?%llx", a);
}
static int known(ULONG64 a) { int i; for (i = 0; i < nmods; i++) if (a >= mods[i].base && a < mods[i].end) return 1; return 0; }
static int id(const char *s) { int i; for (i = nseen - 1; i >= 0; i--) if (!strcmp(seen[i], s)) return i; if (nseen == 20000) return -1; seen[nseen] = _strdup(s); fprintf(out, "S %d%s\n", nseen, s); return nseen++; }

static int sample(HANDLE p, HANDLE t, char *o)
{
    CONTEXT c; ULONG64 fp, pair[2]; SIZE_T r; int n = 0; char *b = o;
    *o = 0; memset(&c, 0, sizeof(c)); c.ContextFlags = CONTEXT_CONTROL | CONTEXT_INTEGER;
    if (SuspendThread(t) == (DWORD)-1) return 0;
    if (GetThreadContext(t, &c)) {
        o += where(o, c.Pc); if (known(c.Lr)) o += where(o, c.Lr);
        for (fp = c.Fp; n < MAXF && fp && !(fp & 7); n++) {
            if (!ReadProcessMemory(p, (void *)fp, pair, 16, &r) || r != 16) break;
            if (pair[1] && pair[1] != c.Lr) o += where(o, pair[1]);
            if (pair[0] <= fp) break;
            fp = pair[0];
        }
    }
    ResumeThread(t); return o > b;
}

int main(int argc, char **argv)
{
    DWORD pid = 0, tids[300], main_tid = 0, wait = GetTickCount(); HANDLE hs[300], p; int n = 0, i, last[300], round = 0, all = argc > 4; ULONG64 was[300]; ULONG64 t0, next, until;
    static char text[MAXF * 64 + 200];
    if (argc < 4 || !(out = fopen(argv[3], "w"))) return 2;
    while (!pid && GetTickCount() - wait < 40000) {
        PROCESSENTRY32 e = {sizeof(e)}; HANDLE s = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
        if (Process32First(s, &e)) do if (!_stricmp(e.szExeFile, argv[1])) pid = e.th32ProcessID; while (!pid && Process32Next(s, &e));
        CloseHandle(s); if (!pid) Sleep(15);
    }
    if (!pid) { fprintf(out, "no process\n"); return 1; }
    p = OpenProcess(PROCESS_ALL_ACCESS, FALSE, pid);
    t0 = GetTickCount64(); until = t0 + atoi(argv[2]) * 1000; fprintf(out, "START %llu\n", t0); SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_HIGHEST);
    for (next = t0; GetTickCount64() < until && WaitForSingleObject(p, 0) == WAIT_TIMEOUT; round++) {
        if (round % 8 == 0) {
            THREADENTRY32 e = {sizeof(e)}; HANDLE s = CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD, 0);
            modules(pid);
            if (Thread32First(s, &e)) do if (e.th32OwnerProcessID == pid) {
                for (i = 0; i < n && tids[i] != e.th32ThreadID; i++);
                if (i == n && n < 300 && (hs[n] = OpenThread(THREAD_ALL_ACCESS, FALSE, e.th32ThreadID))) { if (!n) main_tid = e.th32ThreadID; tids[n] = e.th32ThreadID; was[n] = ~0ull; last[n++] = -2; }
            } while (Thread32Next(s, &e));
            CloseHandle(s);
        }
        for (i = 0; i < n; i++) if (hs[i] && (!i || all || round % 8 == 0)) {
            FILETIME a, b, k, u; ULONG64 cpu = 0; int x;
            if (WaitForSingleObject(hs[i], 0) == WAIT_OBJECT_0) { fprintf(out, "E %llu %x\n", GetTickCount64() - t0, (int)tids[i]); CloseHandle(hs[i]); hs[i] = 0; continue; }
            if (GetThreadTimes(hs[i], &a, &b, &k, &u)) cpu = (((ULONG64)k.dwHighDateTime << 32 | k.dwLowDateTime) + ((ULONG64)u.dwHighDateTime << 32 | u.dwLowDateTime)) / 10000;
            if (all && cpu == was[i] && round % 40) continue;   /* it did nothing since the last time */
            was[i] = cpu;
            x = sample(p, hs[i], text) ? id(text) : -1;
            if (all || x != last[i] || round % 40 == 0) fprintf(out, "T %llu %x %d %llu\n", GetTickCount64() - t0, (int)tids[i], x, cpu);
            last[i] = x;
        }
        next += 25; if (next > GetTickCount64()) Sleep((DWORD)(next - GetTickCount64()));
    }
    fprintf(out, "MAIN %x\nEND %llu rounds %d\n", (int)main_tid, GetTickCount64() - t0, round);
    for (i = 0; i < nmods; i++) fprintf(out, "M %s %llx\n", mods[i].name, mods[i].end - mods[i].base);
    fclose(out); return 0;
}
