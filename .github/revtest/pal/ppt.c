#include <windows.h>
#include <stdio.h>
/* test only: a pretend PowerPoint: like the pretend Word, but says yes to the question about the palette, and two of its threads have a window and do not read their messages. Notes what it found when it opened; closes on WM_CLOSE. argument "crash": dies at once */
static LRESULT CALLBACK proc(HWND w, UINT m, WPARAM a, LPARAM b) { if (m == WM_QUERYNEWPALETTE) return TRUE; if (m == WM_DESTROY) PostQuitMessage(0); return DefWindowProcW(w, m, a, b); }
static DWORD WINAPI deaf(void *e) { MSG m; CreateWindowW(L"OpusApp", L"deaf", WS_POPUP, 0, 0, 10, 10, 0, 0, 0, 0); while (PeekMessageW(&m, 0, 0, 0, PM_REMOVE)) DispatchMessageW(&m); MsgWaitForMultipleObjects(0, 0, FALSE, 100, QS_ALLINPUT); SetEvent(e); Sleep(INFINITE); return 0; }
int WINAPI wWinMain(HINSTANCE i, HINSTANCE b, WCHAR *line, int show)
{
    WNDCLASSW c = {0}; MSG m; FILE *f; DWORD light = 9, n = 4, left = 0; HKEY k; SERVICE_STATUS s = {0}; WCHAR me[300];
    HWND ready = FindWindowW(L"office365-ready", NULL);
    SC_HANDLE sm = OpenSCManagerW(NULL, NULL, SC_MANAGER_CONNECT), sv = OpenServiceW(sm, L"ClickToRunSvc", SERVICE_QUERY_STATUS|SERVICE_START); DWORD t = GetTickCount();
    if (sv) { QueryServiceStatus(sv, &s); n = s.dwCurrentState; while (s.dwCurrentState != SERVICE_RUNNING && GetTickCount() - t < 20000) { StartServiceW(sv, 0, NULL); Sleep(50); QueryServiceStatus(sv, &s); } } else n = 0;
    t = GetTickCount() - t; DWORD state = n; n = 4;
    RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize", L"AppsUseLightTheme", RRF_RT_REG_DWORD, NULL, &light, &n);
    if (!RegOpenKeyW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Office\\16.0\\Common\\ExperimentConfigs\\Ecs\\word", &k)) left = 1;
    RegCreateKeyW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Office\\16.0\\Common\\ExperimentConfigs\\Ecs\\word", &k); RegSetValueExW(k, L"x", 0, REG_SZ, (BYTE *)L"1", 4);
    GetModuleFileNameW(NULL, me, 300);
    f = fopen("C:\\seen.txt", "a"); fprintf(f, "%ls: waiting program %s, service was %lu and took %lu ms, light %lu, old experiments %lu, bridge %s, app id %s, monitors %d of %dx%d, line [%ls]\n", wcsrchr(me, '\\') + 1, ready ? "there" : "no", state, t, light, left, getenv("SODA_IDENTITY_BRIDGE_SOCKET") ? "yes" : "no", getenv("SteamAppId") ? getenv("SteamAppId") : "none", GetSystemMetrics(SM_CMONITORS), GetSystemMetrics(SM_CXVIRTUALSCREEN), GetSystemMetrics(SM_CYVIRTUALSCREEN), line); fclose(f);
    if (GetFileAttributesW(L"C:\\crash") != INVALID_FILE_ATTRIBUTES) { DeleteFileW(L"C:\\crash"); *(volatile int *)0 = 1; }
    c.lpfnWndProc = proc; c.hInstance = i; c.lpszClassName = L"OpusApp"; c.hbrBackground = (HBRUSH)(COLOR_WINDOW + 1); RegisterClassW(&c);
    { HANDLE e = CreateEventW(0, 0, 0, 0); int j; for (j = 0; j < 2; j++) { CreateThread(0, 0, deaf, e, 0, 0); WaitForSingleObject(e, 5000); } }
    HWND w = CreateWindowW(c.lpszClassName, L"Word", WS_OVERLAPPEDWINDOW, 40, 40, 900, 600, NULL, NULL, i, NULL); SetFocus(w); ShowWindow(w, SW_SHOW);
    while (GetMessageW(&m, NULL, 0, 0) > 0) { TranslateMessage(&m); DispatchMessageW(&m); }
    return 0;
}
