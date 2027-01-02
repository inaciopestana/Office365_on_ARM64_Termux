/* test only: a pretend Word that lists folders */
#include <windows.h>
static void ls(const WCHAR *p) { WIN32_FIND_DATAW d; HANDLE h = FindFirstFileW(p, &d); if (h != INVALID_HANDLE_VALUE) { while (FindNextFileW(h, &d)); FindClose(h); } }
static LRESULT CALLBACK proc(HWND w, UINT m, WPARAM a, LPARAM b) { if (m == WM_DESTROY) PostQuitMessage(0); return DefWindowProcW(w, m, a, b); }
int WINAPI wWinMain(HINSTANCE i, HINSTANCE b, WCHAR *line, int show)
{
    WNDCLASSW c = {0}; MSG m; int k; WCHAR t[300]; c.lpfnWndProc = proc; c.hInstance = i; c.lpszClassName = L"OpusApp"; RegisterClassW(&c);
    for (k = 0; k < 20; k++) { ls(L"C:\\windows\\system32\\*"); ls(L"C:\\windows\\Fonts\\*.ttf"); ls(L"C:\\secret folder\\*.docx"); }
    GetEnvironmentVariableW(L"APPDATA", t, 200); lstrcatW(t, L"\\private company\\report.docx"); CloseHandle(CreateFileW(t, GENERIC_READ, 0, NULL, OPEN_EXISTING, 0, NULL));
    CreateWindowW(c.lpszClassName, L"Word", WS_OVERLAPPEDWINDOW | WS_VISIBLE, 40, 40, 900, 600, NULL, NULL, i, NULL);
    while (GetMessageW(&m, NULL, 0, 0) > 0) { TranslateMessage(&m); DispatchMessageW(&m); }
    return 0;
}
