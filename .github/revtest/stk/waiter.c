#include <windows.h>
/* test only: waits 3 s three functions deep, while another thread works */
static volatile int go;
__declspec(noinline) DWORD WINAPI work(void *x) { ULONG64 t = GetTickCount64(); while (GetTickCount64() - t < 2000) go++; Sleep(4000); return 0; }
__declspec(noinline) int gamma_(HANDLE e) { int r = WaitForSingleObject(e, 3000); return r + 1; }
__declspec(noinline) int beta_(HANDLE e) { int r = gamma_(e); return r * 2; }
__declspec(noinline) int alpha_(HANDLE e) { int r = beta_(e); return r + 7; }
int WINAPI wWinMain(HINSTANCE a, HINSTANCE b, WCHAR *c, int d) { HANDLE e; Sleep(700); CreateThread(0, 0, work, 0, 0, 0); e = CreateEventW(0, 1, 0, 0); alpha_(e); MessageBoxW(0, L"end", L"waiter", 0); return 0; }
