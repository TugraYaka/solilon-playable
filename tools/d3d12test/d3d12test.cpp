#include <windows.h>
#include <d3d12.h>
#include <dxgi1_4.h>
#include <stdio.h>

static LRESULT CALLBACK wndproc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp)
{
    if (msg == WM_DESTROY) PostQuitMessage(0);
    return DefWindowProcW(hwnd, msg, wp, lp);
}

#define CHECK(expr) do { HRESULT hr_ = (expr); if (FAILED(hr_)) { printf("FAIL %s hr=0x%08lx\n", #expr, (unsigned long)hr_); fflush(stdout); return 1; } } while (0)

int main(int argc, char **argv)
{
    int frames = argc > 1 ? atoi(argv[1]) : 180;
    IDXGIFactory4 *factory;
    IDXGIAdapter1 *adapter;
    ID3D12Device *device;
    ID3D12CommandQueue *queue;
    IDXGISwapChain3 *swapchain;
    IDXGISwapChain1 *swapchain1;
    ID3D12DescriptorHeap *rtv_heap;
    ID3D12Resource *buffers[2];
    ID3D12CommandAllocator *allocator;
    ID3D12GraphicsCommandList *list;
    ID3D12Fence *fence;
    UINT64 fence_value = 0;
    DXGI_ADAPTER_DESC1 desc;
    WNDCLASSW wc = {0};
    HWND hwnd;
    UINT rtv_size;
    LARGE_INTEGER freq, start, end;

    setvbuf(stdout, NULL, _IONBF, 0);
    CHECK(CreateDXGIFactory1(__uuidof(IDXGIFactory4), (void **)&factory));
    CHECK(factory->EnumAdapters1(0, &adapter));
    adapter->GetDesc1(&desc);
    printf("adapter: %ls vendor=0x%04x vram=%lluMB\n", desc.Description, desc.VendorId,
           (unsigned long long)desc.DedicatedVideoMemory >> 20);
    CHECK(D3D12CreateDevice(adapter, D3D_FEATURE_LEVEL_12_0, __uuidof(ID3D12Device), (void **)&device));
    printf("device: feature level 12_0 OK\n");

    D3D12_COMMAND_QUEUE_DESC qdesc = {};
    qdesc.Type = D3D12_COMMAND_LIST_TYPE_DIRECT;
    CHECK(device->CreateCommandQueue(&qdesc, __uuidof(ID3D12CommandQueue), (void **)&queue));

    wc.lpfnWndProc = wndproc;
    wc.hInstance = GetModuleHandleW(NULL);
    wc.lpszClassName = L"d3d12test";
    RegisterClassW(&wc);
    int width = argc > 3 ? atoi(argv[2]) : 800, height = argc > 3 ? atoi(argv[3]) : 500;
    if (argc > 3)
    {
        DEVMODEW mode = {0};
        SetProcessDPIAware();
        mode.dmSize = sizeof(mode);
        mode.dmPelsWidth = width;
        mode.dmPelsHeight = height;
        mode.dmFields = DM_PELSWIDTH | DM_PELSHEIGHT;
        printf("mode change %ld\n", ChangeDisplaySettingsW(&mode, CDS_FULLSCREEN));
        hwnd = CreateWindowW(L"d3d12test", L"Playable D3D12 Test", WS_POPUP | WS_VISIBLE,
                             0, 0, width, height, NULL, NULL, wc.hInstance, NULL);
    }
    else
        hwnd = CreateWindowW(L"d3d12test", L"Playable D3D12 Test", WS_OVERLAPPEDWINDOW | WS_VISIBLE,
                             100, 100, 800, 500, NULL, NULL, wc.hInstance, NULL);

    DXGI_SWAP_CHAIN_DESC1 sd = {};
    sd.Width = width;
    sd.Height = height;
    sd.Format = DXGI_FORMAT_R8G8B8A8_UNORM;
    sd.SampleDesc.Count = 1;
    sd.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT;
    sd.BufferCount = 2;
    sd.SwapEffect = DXGI_SWAP_EFFECT_FLIP_DISCARD;
    CHECK(factory->CreateSwapChainForHwnd(queue, hwnd, &sd, NULL, NULL, &swapchain1));
    CHECK(swapchain1->QueryInterface(__uuidof(IDXGISwapChain3), (void **)&swapchain));
    printf("swapchain: OK\n");

    D3D12_DESCRIPTOR_HEAP_DESC hd = {};
    hd.NumDescriptors = 2;
    hd.Type = D3D12_DESCRIPTOR_HEAP_TYPE_RTV;
    CHECK(device->CreateDescriptorHeap(&hd, __uuidof(ID3D12DescriptorHeap), (void **)&rtv_heap));
    rtv_size = device->GetDescriptorHandleIncrementSize(D3D12_DESCRIPTOR_HEAP_TYPE_RTV);
    D3D12_CPU_DESCRIPTOR_HANDLE rtv = rtv_heap->GetCPUDescriptorHandleForHeapStart();
    for (int i = 0; i < 2; i++)
    {
        CHECK(swapchain->GetBuffer(i, __uuidof(ID3D12Resource), (void **)&buffers[i]));
        D3D12_CPU_DESCRIPTOR_HANDLE h = rtv;
        h.ptr += i * rtv_size;
        device->CreateRenderTargetView(buffers[i], NULL, h);
    }
    CHECK(device->CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT, __uuidof(ID3D12CommandAllocator), (void **)&allocator));
    CHECK(device->CreateCommandList(0, D3D12_COMMAND_LIST_TYPE_DIRECT, allocator, NULL, __uuidof(ID3D12GraphicsCommandList), (void **)&list));
    list->Close();
    CHECK(device->CreateFence(0, D3D12_FENCE_FLAG_NONE, __uuidof(ID3D12Fence), (void **)&fence));
    HANDLE event = CreateEventW(NULL, FALSE, FALSE, NULL);

    QueryPerformanceFrequency(&freq);
    QueryPerformanceCounter(&start);
    for (int f = 0; f < frames; f++)
    {
        MSG msg;
        while (PeekMessageW(&msg, NULL, 0, 0, PM_REMOVE)) { TranslateMessage(&msg); DispatchMessageW(&msg); }
        UINT index = swapchain->GetCurrentBackBufferIndex();
        allocator->Reset();
        list->Reset(allocator, NULL);
        D3D12_RESOURCE_BARRIER b = {};
        b.Type = D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;
        b.Transition.pResource = buffers[index];
        b.Transition.Subresource = D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;
        b.Transition.StateBefore = D3D12_RESOURCE_STATE_PRESENT;
        b.Transition.StateAfter = D3D12_RESOURCE_STATE_RENDER_TARGET;
        list->ResourceBarrier(1, &b);
        D3D12_CPU_DESCRIPTOR_HANDLE h = rtv;
        h.ptr += index * rtv_size;
        float t = (float)f / frames;
        float color[4] = { 0.1f + 0.8f * t, 0.3f, 0.9f - 0.8f * t, 1.0f };
        list->ClearRenderTargetView(h, color, 0, NULL);
        b.Transition.StateBefore = D3D12_RESOURCE_STATE_RENDER_TARGET;
        b.Transition.StateAfter = D3D12_RESOURCE_STATE_PRESENT;
        list->ResourceBarrier(1, &b);
        list->Close();
        ID3D12CommandList *lists[] = { list };
        queue->ExecuteCommandLists(1, lists);
        CHECK(swapchain->Present(1, 0));
        queue->Signal(fence, ++fence_value);
        if (fence->GetCompletedValue() < fence_value)
        {
            fence->SetEventOnCompletion(fence_value, event);
            WaitForSingleObject(event, INFINITE);
        }
    }
    QueryPerformanceCounter(&end);
    printf("presented %d frames in %.2fs (%.1f fps)\n", frames,
           (double)(end.QuadPart - start.QuadPart) / freq.QuadPart,
           frames / ((double)(end.QuadPart - start.QuadPart) / freq.QuadPart));
    printf("RESULT: D3D12 OK\n");
    return 0;
}
