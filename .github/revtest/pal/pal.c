#include <windows.h>
#include <stdio.h>
/* test only: a window that says yes to the question about the palette, and two threads with a window that do not read their messages */
static int asked, changing, yes;
static LRESULT CALLBACK proc(HWND w, UINT m, WPARAM a, LPARAM b) { if (m == WM_QUERYNEWPALETTE) { asked++; return yes; } if (m == WM_PALETTEISCHANGING) changing++; return DefWindowProcW(w, m, a, b); }
static DWORD WINAPI deaf(void *e) { MSG m; CreateWindowW(L"pal", L"deaf", WS_POPUP, 0, 0, 10, 10, 0, 0, 0, 0); while (PeekMessageW(&m, 0, 0, 0, PM_REMOVE)) DispatchMessageW(&m); MsgWaitForMultipleObjects(0, 0, FALSE, 100, QS_ALLINPUT); SetEvent(e); Sleep(INFINITE); return 0; }
int main(void)
{
    WNDCLASSW c = {0}; HANDLE e = CreateEventW(0, 0, 0, 0); HWND w, w2; ULONGLONG t; int i; HDC dc = GetDC(0); MSG m;
    c.lpfnWndProc = proc; c.lpszClassName = L"pal"; RegisterClassW(&c);
    for (i = 0; i < 2; i++) { CreateThread(0, 0, deaf, e, 0, 0); WaitForSingleObject(e, 5000); }
    w = CreateWindowW(L"pal", L"main", WS_OVERLAPPEDWINDOW, 50, 50, 300, 200, 0, 0, 0, 0); w2 = CreateWindowW(L"pal", L"second", WS_OVERLAPPEDWINDOW | WS_VISIBLE, 400, 50, 300, 200, 0, 0, 0, 0);
    while (PeekMessageW(&m, 0, 0, 0, PM_REMOVE)) DispatchMessageW(&m);
    ShowWindow(w, SW_SHOWNOACTIVATE); asked = changing = 0; yes = 1; t = GetTickCount64(); SetFocus(w); t = GetTickCount64() - t;
    printf("%d bits, palette %s: SetFocus took %llu ms, asked about the palette %d, told the others %d, focus %s, active %s\n", GetDeviceCaps(dc, BITSPIXEL), GetDeviceCaps(dc, RASTERCAPS) & RC_PALETTE ? "yes" : "no", t, asked, changing, GetFocus() == w ? "ok" : "WRONG", GetActiveWindow() == w ? "ok" : "WRONG");
    fflush(stdout); TerminateProcess(GetCurrentProcess(), t > 500); return 0;
}
