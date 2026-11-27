#include <windows.h>
#include <xinput.h>
#include <stdio.h>

int main(void)
{
    XINPUT_STATE state;
    DWORD i, t;

    for (t = 0; t < 10; t++)
    {
        for (i = 0; i < XUSER_MAX_COUNT; i++)
        {
            if (XInputGetState(i, &state) != ERROR_SUCCESS) continue;
            printf("pad %lu connected buttons %04x lx %d ly %d lt %u rt %u\n", i, state.Gamepad.wButtons,
                   state.Gamepad.sThumbLX, state.Gamepad.sThumbLY, state.Gamepad.bLeftTrigger, state.Gamepad.bRightTrigger);
        }
        fflush(stdout);
        Sleep(300);
    }
    return 0;
}
