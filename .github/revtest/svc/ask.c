/* ask.exe LIBRARY OUT.TXT SECONDS -- loads AppvIsvSubsystems64.dll of the installed Office, as Word does when it starts: the library then asks
 * the service of Office (Click-to-Run) about the installation, and the first time the service needs about a second. Notes how long it took. */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
int wmain(int argc, WCHAR **argv)
{
    FILE *o; HMODULE m; LARGE_INTEGER f, a, b; BOOL (WINAPI *hooked)(void) = NULL; DWORD e;
    if (argc < 4 || !(o = _wfopen(argv[2], L"a"))) return 2;
    SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOOPENFILEERRORBOX);
    QueryPerformanceFrequency(&f); QueryPerformanceCounter(&a); SetLastError(0);
    m = LoadLibraryExW(argv[1], NULL, LOAD_WITH_ALTERED_SEARCH_PATH); e = m ? 0 : GetLastError(); QueryPerformanceCounter(&b);
    if (m) hooked = (void *)GetProcAddress(m, "IsProcessHooked");
    fprintf(o, "ASK loaded %s, error %lu, %.0f ms, export %s\n", m ? "yes" : "no", e, (b.QuadPart - a.QuadPart) * 1000.0 / f.QuadPart, hooked ? "yes" : "no"); fclose(o);
    Sleep(_wtoi(argv[3]) * 1000); TerminateProcess(GetCurrentProcess(), m ? 0 : 1); return 0;
}
