#include <windows.h>
int __cdecl run_test(void);
void entry(void) { ExitProcess(run_test()); }
int __cdecl run_test(void)
{
    typedef int (*call_t)(void *);
    DWORD z, n = GetFileVersionInfoSizeW(L"C:\\windows\\system32\\kernel32.dll", &z);
    HMODULE m = LoadLibraryW(L"AppVIsvSubsystems64.dll");
    call_t c = m ? (call_t)GetProcAddress(m, "call_it") : 0;
    int i, r = 0;
    if (!c) return 2;
    if (!n) return 3;
    if (c((void *)GetProcAddress(m, "keeps")) != 1) return 4;
    for (i = 0; i < 200; i++) r += c((void *)GetProcAddress(m, "loses"));
    return r == 200 ? 77 : 5;
}
