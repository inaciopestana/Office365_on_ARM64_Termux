/* ask.exe -- makes the Click-to-Run service of Office ready for the first app (docs/11). Runs once, a moment after ready.exe.
 * Each app of Office loads AppvIsvSubsystems64.dll, which asks the service about the installation before anything else. The first answer
 * takes a second or more, because the service reads the description of the whole Office; the ones after that are immediate. This program
 * loads that library, and so asks the same question, and ends. The service only answers to programs that are in the folder of Office:
 * launch.sh puts a copy of this one there, with the name office365-ask.exe. */
#include <windows.h>

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE before, WCHAR *line, int show)
{
    HMODULE library;
    SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX | SEM_NOOPENFILEERRORBOX);
    library = LoadLibraryW(L"AppvIsvSubsystems64.dll");         /* the one beside this program */
    TerminateProcess(GetCurrentProcess(), library ? 0 : 1);     /* the library changed this process for Office: nothing else runs in it */
    return 0;
}
