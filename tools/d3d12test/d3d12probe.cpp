#include <windows.h>
#include <d3d12.h>
#include <dxgi1_6.h>
#include <stdio.h>

extern "C" { __declspec(dllexport) extern const UINT D3D12SDKVersion = 614; }
extern "C" { __declspec(dllexport) extern const char *D3D12SDKPath; const char *D3D12SDKPath = ".\\D3D12-REDIST\\"; }

#define IFACE(T) do { void *p = NULL; HRESULT hr = device->QueryInterface(__uuidof(T), &p); printf("%-28s %s\n", #T, SUCCEEDED(hr) ? "yes" : "NO"); if (p) ((IUnknown *)p)->Release(); } while (0)

template <typename T> static HRESULT feature(ID3D12Device *device, D3D12_FEATURE f, T &data)
{
    return device->CheckFeatureSupport(f, &data, sizeof(data));
}

int main()
{
    HMODULE d3d12 = LoadLibraryA("d3d12.dll");
    printf("D3D12GetInterface %p\n", (void *)GetProcAddress(d3d12, "D3D12GetInterface"));
    printf("D3D12Core loaded %p\n", (void *)GetModuleHandleA("D3D12Core.dll"));

    IDXGIFactory6 *factory = NULL;
    HRESULT hr = CreateDXGIFactory2(0, __uuidof(IDXGIFactory6), (void **)&factory);
    printf("CreateDXGIFactory2(IDXGIFactory6) hr=0x%08lx\n", (unsigned long)hr);
    if (FAILED(hr)) return 1;

    IDXGIAdapter1 *adapter = NULL;
    hr = factory->EnumAdapterByGpuPreference(0, DXGI_GPU_PREFERENCE_HIGH_PERFORMANCE, __uuidof(IDXGIAdapter1), (void **)&adapter);
    printf("EnumAdapterByGpuPreference hr=0x%08lx\n", (unsigned long)hr);
    if (FAILED(hr)) return 1;
    DXGI_ADAPTER_DESC1 desc;
    adapter->GetDesc1(&desc);
    printf("adapter %ls vendor=%04x device=%04x vram=%lluMB flags=%u\n", desc.Description, desc.VendorId, desc.DeviceId,
           (unsigned long long)desc.DedicatedVideoMemory >> 20, desc.Flags);

    IDXGIAdapter4 *adapter4 = NULL;
    printf("IDXGIAdapter4 %s\n", SUCCEEDED(adapter->QueryInterface(__uuidof(IDXGIAdapter4), (void **)&adapter4)) ? "yes" : "NO");

    ID3D12Device *device = NULL;
    static const D3D_FEATURE_LEVEL levels[] = {D3D_FEATURE_LEVEL_12_2, D3D_FEATURE_LEVEL_12_1, D3D_FEATURE_LEVEL_12_0};
    for (D3D_FEATURE_LEVEL level : levels)
    {
        hr = D3D12CreateDevice(adapter, level, __uuidof(ID3D12Device), (void **)&device);
        printf("D3D12CreateDevice FL%x hr=0x%08lx\n", level, (unsigned long)hr);
        if (SUCCEEDED(hr)) break;
    }
    if (!device) return 1;

    IFACE(ID3D12Device1); IFACE(ID3D12Device2); IFACE(ID3D12Device3); IFACE(ID3D12Device4); IFACE(ID3D12Device5);
    IFACE(ID3D12Device6); IFACE(ID3D12Device7); IFACE(ID3D12Device8); IFACE(ID3D12Device9); IFACE(ID3D12Device10);

    D3D12_FEATURE_DATA_FEATURE_LEVELS fl = {};
    fl.NumFeatureLevels = 3;
    fl.pFeatureLevelsRequested = levels;
    hr = feature(device, D3D12_FEATURE_FEATURE_LEVELS, fl);
    printf("max FL hr=0x%08lx %x\n", (unsigned long)hr, fl.MaxSupportedFeatureLevel);

    D3D12_FEATURE_DATA_SHADER_MODEL sm = {D3D_SHADER_MODEL_6_7};
    hr = feature(device, D3D12_FEATURE_SHADER_MODEL, sm);
    printf("shader model hr=0x%08lx %x\n", (unsigned long)hr, sm.HighestShaderModel);

    D3D12_FEATURE_DATA_ROOT_SIGNATURE rs = {D3D_ROOT_SIGNATURE_VERSION_1_1};
    hr = feature(device, D3D12_FEATURE_ROOT_SIGNATURE, rs);
    printf("root sig hr=0x%08lx %x\n", (unsigned long)hr, rs.HighestVersion);

    D3D12_FEATURE_DATA_D3D12_OPTIONS o = {};
    hr = feature(device, D3D12_FEATURE_D3D12_OPTIONS, o);
    printf("options hr=0x%08lx binding=%d tiled=%d heap=%d rov=%d\n", (unsigned long)hr, o.ResourceBindingTier, o.TiledResourcesTier, o.ResourceHeapTier, o.ROVsSupported);

    D3D12_FEATURE_DATA_D3D12_OPTIONS5 o5 = {};
    hr = feature(device, D3D12_FEATURE_D3D12_OPTIONS5, o5);
    printf("options5 hr=0x%08lx raytracing=%d renderpass=%d\n", (unsigned long)hr, o5.RaytracingTier, o5.RenderPassesTier);

    D3D12_FEATURE_DATA_D3D12_OPTIONS7 o7 = {};
    hr = feature(device, D3D12_FEATURE_D3D12_OPTIONS7, o7);
    printf("options7 hr=0x%08lx mesh=%d sampler=%d\n", (unsigned long)hr, o7.MeshShaderTier, o7.SamplerFeedbackTier);

    D3D12_FEATURE_DATA_D3D12_OPTIONS12 o12 = {};
    hr = feature(device, D3D12_FEATURE_D3D12_OPTIONS12, o12);
    printf("options12 hr=0x%08lx enhanced_barriers=%d\n", (unsigned long)hr, o12.EnhancedBarriersSupported);

    static const D3D12_FEATURE extra[] = {D3D12_FEATURE_D3D12_OPTIONS1, D3D12_FEATURE_D3D12_OPTIONS2, D3D12_FEATURE_D3D12_OPTIONS3,
        D3D12_FEATURE_D3D12_OPTIONS4, D3D12_FEATURE_D3D12_OPTIONS6, D3D12_FEATURE_D3D12_OPTIONS8, D3D12_FEATURE_D3D12_OPTIONS9,
        D3D12_FEATURE_D3D12_OPTIONS10, D3D12_FEATURE_D3D12_OPTIONS11, D3D12_FEATURE_D3D12_OPTIONS13, D3D12_FEATURE_D3D12_OPTIONS14,
        D3D12_FEATURE_D3D12_OPTIONS15, D3D12_FEATURE_D3D12_OPTIONS16};
    for (UINT i = 0; i < ARRAYSIZE(extra); i++)
    {
        D3D12_FEATURE f = extra[i];
        BYTE buf[256] = {};
        static const UINT sizes[] = {sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS1), sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS2),
            sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS3), sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS4), sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS6),
            sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS8), sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS9), sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS10),
            sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS11), sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS13), sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS14),
            sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS15), sizeof(D3D12_FEATURE_DATA_D3D12_OPTIONS16)};
        hr = device->CheckFeatureSupport(f, buf, sizes[i]);
        printf("feature %d hr=0x%08lx\n", f, (unsigned long)hr);
    }
    printf("D3D12Core loaded after device %p\n", (void *)GetModuleHandleA("D3D12Core.dll"));
    fflush(stdout);
    return 0;
}
