#include <windows.h>
#include <d3d11.h>
#include <dxgi.h>
#include <stdio.h>

static LRESULT CALLBACK wndproc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp)
{
    if (msg == WM_DESTROY) PostQuitMessage(0);
    return DefWindowProcW(hwnd, msg, wp, lp);
}

int main(int argc, char **argv)
{
    int frames = argc > 1 ? atoi(argv[1]) : 300;
    WNDCLASSW wc = {0};
    DXGI_SWAP_CHAIN_DESC sd = {0};
    IDXGISwapChain *swapchain;
    ID3D11Device *device;
    ID3D11DeviceContext *context;
    ID3D11Texture2D *backbuffer;
    ID3D11RenderTargetView *rtv;
    D3D_FEATURE_LEVEL level;
    LARGE_INTEGER freq, start, end;
    HRESULT hr;
    HWND hwnd;

    wc.lpfnWndProc = wndproc;
    wc.hInstance = GetModuleHandleW(NULL);
    wc.lpszClassName = L"d3d11test";
    RegisterClassW(&wc);
    hwnd = CreateWindowW(L"d3d11test", L"Playable D3D11 Test", WS_OVERLAPPEDWINDOW | WS_VISIBLE,
                         100, 100, 800, 500, NULL, NULL, wc.hInstance, NULL);

    sd.BufferCount = 2;
    sd.BufferDesc.Width = 800;
    sd.BufferDesc.Height = 500;
    sd.BufferDesc.Format = DXGI_FORMAT_R8G8B8A8_UNORM;
    sd.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT;
    sd.OutputWindow = hwnd;
    sd.SampleDesc.Count = 1;
    sd.Windowed = TRUE;
    sd.SwapEffect = DXGI_SWAP_EFFECT_FLIP_DISCARD;

    hr = D3D11CreateDeviceAndSwapChain(NULL, D3D_DRIVER_TYPE_HARDWARE, NULL, 0, NULL, 0, D3D11_SDK_VERSION,
                                       &sd, &swapchain, &device, &level, &context);
    printf("D3D11CreateDeviceAndSwapChain hr=0x%08lx level=%x\n", (unsigned long)hr, level);
    if (FAILED(hr)) return 1;
    swapchain->GetBuffer(0, __uuidof(ID3D11Texture2D), (void **)&backbuffer);
    device->CreateRenderTargetView(backbuffer, NULL, &rtv);

    QueryPerformanceFrequency(&freq);
    QueryPerformanceCounter(&start);
    for (int i = 0; i < frames; i++)
    {
        MSG msg;
        float color[4] = {0.2f, 0.5f + 0.5f * (i % 60) / 60.0f, 0.3f, 1.0f};
        while (PeekMessageW(&msg, NULL, 0, 0, PM_REMOVE)) DispatchMessageW(&msg);
        context->OMSetRenderTargets(1, &rtv, NULL);
        context->ClearRenderTargetView(rtv, color);
        swapchain->Present(0, 0);
    }
    QueryPerformanceCounter(&end);
    printf("presented %d frames in %.2fs (%.1f fps)\n", frames, (double)(end.QuadPart - start.QuadPart) / freq.QuadPart,
           frames * (double)freq.QuadPart / (end.QuadPart - start.QuadPart));
    return 0;
}
