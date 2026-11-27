#include <windows.h>
#include <stdio.h>

int main(int argc, char **argv)
{
    DEVMODEW mode = {0};
    int w = argc > 1 ? atoi(argv[1]) : 1280, h = argc > 2 ? atoi(argv[2]) : 720;
    HWND hwnd;
    RECT rect;
    LONG ret;

    if (argc > 3) SetProcessDPIAware();
    mode.dmSize = sizeof(mode);
    EnumDisplaySettingsW(NULL, ENUM_CURRENT_SETTINGS, &mode);
    printf("current %lux%lu screen %dx%d\n", mode.dmPelsWidth, mode.dmPelsHeight, GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN));
    mode.dmPelsWidth = w;
    mode.dmPelsHeight = h;
    mode.dmFields = DM_PELSWIDTH | DM_PELSHEIGHT;
    ret = ChangeDisplaySettingsW(&mode, CDS_FULLSCREEN);
    printf("change to %dx%d ret %ld screen %dx%d\n", w, h, ret, GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN));
    hwnd = CreateWindowExW(0, L"STATIC", L"Mode Test", WS_POPUP | WS_VISIBLE, 0, 0, w, h, NULL, NULL, NULL, NULL);
    GetWindowRect(hwnd, &rect);
    printf("window %ld,%ld %ldx%ld\n", rect.left, rect.top, rect.right - rect.left, rect.bottom - rect.top);
    fflush(stdout);
    Sleep(1500);
    ChangeDisplaySettingsW(NULL, 0);
    printf("restored screen %dx%d\n", GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN));
    return 0;
}
