/* Forwarding version.dll for Office 2108 + crash guard: restores the rbx register that gets lost
 * on the way back from NtClose inside AppVIsvSubsystems64.dll. It only acts if the code bytes match. */
#include <windows.h>
typedef unsigned long long u64;
typedef int (__cdecl *out_t)(const char *);
static out_t out;
static volatile LONG seen, repairs;

static char *s_(char *p, const char *s) { while (*s) *p++ = *s++; return p; }
static char *x_(char *p, u64 v) { int i = 60; while (i && !(v >> i)) i -= 4; for (; i >= 0; i -= 4) *p++ = "0123456789abcdef"[(v >> i) & 15]; return p; }
static int same(const unsigned char *a, const unsigned char *b, int n) { while (n--) if (*a++ != *b++) return 0; return 1; }
static void say(char *b, char *p) { *p++ = '\n'; *p = 0; if (out) out(b); }

static void stack(const char *what, const CONTEXT *c, u64 lo, u64 hi)
{
    char b[640], *p;
    int i, j;
    for (i = 0; i < 40; i += 5)
    {
        p = x_(s_(x_(s_(s_(b, "guard2108: "), what), GetCurrentThreadId()), " sp+"), i * 8);
        p = s_(p, ":");
        for (j = i; j < i + 5; j++)
        {
            u64 a = c->Rsp + j * 8;
            if ((a & 7) || a < lo || a + 8 > hi) return;
            p = x_(s_(p, " "), *(u64 *)a);
        }
        say(b, p);
    }
}

static LONG CALLBACK handler(EXCEPTION_POINTERS *e)
{
    static const unsigned char after[] = {0xc6,0x43,0x08,0x01,0x48,0x83,0xc4,0x20,0x5b,0xc3};  /* mov byte [rbx+8],1; add rsp,20h; pop rbx; ret */
    static const unsigned char start[] = {0x40,0x53,0x48,0x83,0xec,0x20,0x48,0x8b,0xd9};      /* push rbx; sub rsp,20h; mov rbx,rcx */
    static const unsigned char lea[] = {0x48,0x8d,0x4c,0x24};                                  /* lea rcx,[rsp+n] */
    CONTEXT *c = e->ContextRecord;
    char b[640], *p;
    u64 lo = __readgsqword(0x10), hi = __readgsqword(8), base, end, ret, right;
    HMODULE m;

    if (e->ExceptionRecord->ExceptionCode != EXCEPTION_ACCESS_VIOLATION) return EXCEPTION_CONTINUE_SEARCH;
    if ((m = GetModuleHandleW(L"AppVIsvSubsystems64.dll")))
    {
        base = (u64)m;
        end = base + ((IMAGE_NT_HEADERS *)(base + ((IMAGE_DOS_HEADER *)base)->e_lfanew))->OptionalHeader.SizeOfImage;
        if (c->Rip >= base + 0x1000 && c->Rip + 16 < end && same((void *)c->Rip, after, sizeof(after)) &&
            same((void *)(c->Rip - 0x24), start, sizeof(start)) && !(c->Rsp & 7) && c->Rsp >= lo && c->Rsp + 0x140 < hi)
        {
            ret = *(u64 *)(c->Rsp + 0x28);
            if (ret >= base + 0x1000 && ret < end && same((void *)(ret - 10), lea, 4) && *(unsigned char *)(ret - 5) == 0xe8 &&
                ret + *(int *)(ret - 4) == c->Rip - 0x24)
            {
                right = c->Rsp + 0x30 + *(signed char *)(ret - 6);
                if (c->Rbx != right)
                {
                    LONG n = InterlockedIncrement(&repairs);
                    u64 wrong = c->Rbx;
                    c->Rbx = right;
                    if (n > 20) return EXCEPTION_CONTINUE_EXECUTION;
                    p = x_(s_(b, "guard2108: repair #"), n);
                    p = x_(s_(p, " rva "), c->Rip - base);
                    p = x_(s_(p, " rbx "), wrong);
                    p = x_(s_(p, " -> "), right);
                    p = x_(s_(p, " saved "), *(u64 *)(c->Rsp + 0x10));
                    p = x_(s_(p, " object "), *(u64 *)(right + 0x10));
                    p = x_(s_(p, " rdx "), c->Rdx); p = x_(s_(p, " r8 "), c->R8); p = x_(s_(p, " r11 "), c->R11);
                    say(b, p);
                    if (n <= 3) stack("repair ", c, lo, hi);
                    return EXCEPTION_CONTINUE_EXECUTION;
                }
            }
        }
    }
    if (InterlockedIncrement(&seen) <= 8)
    {
        p = x_(s_(b, "guard2108: access "), GetCurrentThreadId());
        p = x_(s_(p, " rip "), c->Rip); p = x_(s_(p, " at "), e->ExceptionRecord->ExceptionInformation[1]);
        p = x_(s_(p, " rsp "), c->Rsp); p = x_(s_(p, " rbx "), c->Rbx); p = x_(s_(p, " rcx "), c->Rcx);
        p = x_(s_(p, " rdx "), c->Rdx); p = x_(s_(p, " rsi "), c->Rsi); p = x_(s_(p, " rdi "), c->Rdi);
        say(b, p);
    }
    return EXCEPTION_CONTINUE_SEARCH;
}

BOOL WINAPI DllMain(HINSTANCE inst, DWORD reason, void *r)
{
    static void *h;
    if (reason == DLL_PROCESS_ATTACH)
    {
        char b[64], *p;
        DisableThreadLibraryCalls(inst);
        out = (out_t)GetProcAddress(GetModuleHandleW(L"ntdll.dll"), "__wine_dbg_output");
        h = AddVectoredExceptionHandler(1, handler);
        p = s_(b, h ? "guard2108: active " : "guard2108: FAILED ");
        say(b, x_(p, GetCurrentProcessId()));
    }
    else if (reason == DLL_PROCESS_DETACH && !r && h) RemoveVectoredExceptionHandler(h);
    return TRUE;
}
