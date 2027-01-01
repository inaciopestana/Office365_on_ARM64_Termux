/* ready.exe -- keeps the Windows of Office running while no Office app is open, so that the next one opens sooner (docs/11).
 * Wine ends its services 3 seconds after the last program, and its desktop after 1. This program does nothing but be there:
 * it starts what Word, Excel and PowerPoint need (the desktop, COM, the Click-to-Run service), says "ready" and waits.
 * It ends with Wine (wineserver -k), or when somebody closes it (taskkill). */
#include <windows.h>
#include <stdio.h>

static BOOL running(SC_HANDLE service, DWORD limit)
{
    SERVICE_STATUS s;
    DWORD start = GetTickCount();
    while (QueryServiceStatus(service, &s)) {
        if (s.dwCurrentState == SERVICE_RUNNING) return TRUE;
        if (s.dwCurrentState == SERVICE_STOPPED || GetTickCount() - start > limit) return FALSE;
        Sleep(50);
    }
    return FALSE;
}

static const char *wake(SC_HANDLE manager, const WCHAR *name, DWORD limit)
{
    SC_HANDLE service = OpenServiceW(manager, name, SERVICE_START | SERVICE_QUERY_STATUS);
    const char *result = "not there";
    if (!service) return result;
    if (!running(service, limit)) StartServiceW(service, 0, NULL);
    result = running(service, limit) ? "running" : "not running";
    CloseServiceHandle(service);
    return result;
}

static LRESULT CALLBACK proc(HWND w, UINT m, WPARAM a, LPARAM b)
{
    if (m == WM_CLOSE || m == WM_DESTROY) { PostQuitMessage(0); return 0; }
    return DefWindowProcW(w, m, a, b);
}

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE before, WCHAR *line, int show)
{
    WNDCLASSW c = {0};
    SC_HANDLE manager;
    MSG m;
    DWORD start = GetTickCount();

    c.lpfnWndProc = proc; c.hInstance = instance; c.lpszClassName = L"office365-ready";
    RegisterClassW(&c);
    GetDesktopWindow();                                             /* starts Wine's desktop (explorer.exe) */
    if (!CreateWindowExW(0, c.lpszClassName, L"", WS_POPUP, 0, 0, 1, 1, NULL, NULL, instance, NULL)) { puts("no window"); return 1; }
    printf("desktop after %lu ms\n", GetTickCount() - start); fflush(stdout);
    if ((manager = OpenSCManagerW(NULL, NULL, SC_MANAGER_CONNECT))) {
        printf("COM %s", wake(manager, L"RpcSs", 10000)); printf(" after %lu ms\n", GetTickCount() - start); fflush(stdout);
        printf("Click-to-Run %s", wake(manager, L"ClickToRunSvc", 30000)); printf(" after %lu ms\n", GetTickCount() - start);
        CloseServiceHandle(manager);
    }
    puts("ready"); fflush(stdout);
    while (GetMessageW(&m, NULL, 0, 0) > 0) DispatchMessageW(&m);
    return 0;
}
