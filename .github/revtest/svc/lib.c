/* test only: a pretend AppvIsvSubsystems64.dll. The first program that loads it in a session of Wine waits 1 second. */
#include <windows.h>
__declspec(dllexport) BOOL WINAPI IsProcessHooked(void) { return TRUE; }
BOOL WINAPI DllMain(HINSTANCE i, DWORD r, void *p)
{
    WCHAR b[8];
    if (r != DLL_PROCESS_ATTACH) return TRUE;
    HKEY k; if (!GlobalFindAtomW(L"asked-already")) { Sleep(1000); GlobalAddAtomW(L"asked-already"); }
    return TRUE;
}
