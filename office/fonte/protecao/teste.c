#include <windows.h>
int __cdecl testa(void);
void entrada(void) { ExitProcess(testa()); }
int __cdecl testa(void)
{
    typedef int (*chama_t)(void *);
    DWORD z, n = GetFileVersionInfoSizeW(L"C:\\windows\\system32\\kernel32.dll", &z);
    HMODULE m = LoadLibraryW(L"AppVIsvSubsystems64.dll");
    chama_t c = m ? (chama_t)GetProcAddress(m, "chama") : 0;
    int i, r = 0;
    if (!c) return 2;
    if (!n) return 3;
    if (c((void *)GetProcAddress(m, "mantem")) != 1) return 4;
    for (i = 0; i < 200; i++) r += c((void *)GetProcAddress(m, "perde"));
    return r == 200 ? 77 : 5;
}
