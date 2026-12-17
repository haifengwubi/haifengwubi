// hfwb-loadtest：在本进程的架构下检查海峰五笔输入法能否载入、创建和激活。装好输入法后在 CI 里运行，
// 分别以 x86、x64、Arm64 版运行，就能核对 32 位、64 位、Arm 程序里输入法是否可用。
//
//   hfwb-loadtest [DLL 路径]
//
// 依次检查：
//   1. 直接载入 DLL 文件（给了路径时），取 DllGetClassObject 并创建文本服务对象；
//   2. 按注册表经 COM 创建文本服务对象（InprocServer32 指向的文件须能载入本进程）；
//   3. 建一个 TSF 线程管理器，直接调用文本服务的 ActivateEx、Deactivate；
//   4. 查键盘配置的注册与启用状态；
//   5. 像用户按 Win+空格 那样，让 TSF 在本进程切换到海峰五笔，再核对它确实已激活。
// 全部通过返回 0，否则返回 1。

#include <windows.h>
#include <msctf.h>
#include <stdio.h>

static const CLSID kClsid = { 0x88a93c8c, 0x0960, 0x48a2, { 0xa4, 0xff, 0x02, 0x5e, 0xd0, 0x77, 0x58, 0xb0 } };
static const GUID kProfile = { 0xe7dc6532, 0x96bd, 0x46b8, { 0xa0, 0xa0, 0x56, 0xa2, 0x8f, 0x16, 0xff, 0x39 } };
static const LANGID kLangid = 0x0804;

static int g_failed = 0;
static const wchar_t *g_dllPath = nullptr;

static void Step(const char *what)
{
    printf("  …%s\n", what);
}

static void Report(bool ok, const char *what, HRESULT hr = S_OK)
{
    if (ok)
    {
        printf("[通过] %s\n", what);
    }
    else
    {
        printf("[失败] %s（0x%08lX）\n", what, static_cast<unsigned long>(hr));
        g_failed++;
    }
}

static const char *ProcessArch()
{
#if defined(_M_ARM64EC)
    return "Arm64EC";
#elif defined(_M_ARM64)
    return "Arm64";
#elif defined(_M_X64)
    return "x64";
#elif defined(_M_IX86)
    return "x86";
#else
    return "?";
#endif
}

static const char *NativeArch()
{
    typedef BOOL (WINAPI *PFN)(HANDLE, USHORT *, USHORT *);
    PFN isWow64Process2 = reinterpret_cast<PFN>(GetProcAddress(GetModuleHandleW(L"kernel32.dll"), "IsWow64Process2"));
    USHORT process = 0, native = 0;
    if (!isWow64Process2 || !isWow64Process2(GetCurrentProcess(), &process, &native))
    {
        return "?";
    }
    switch (native)
    {
    case IMAGE_FILE_MACHINE_AMD64: return "x64";
    case IMAGE_FILE_MACHINE_ARM64: return "Arm64";
    case IMAGE_FILE_MACHINE_I386:  return "x86";
    default:                       return "?";
    }
}

static void TestDirectLoad(const wchar_t *path)
{
    Step("LoadLibraryEx");
    HMODULE module = LoadLibraryExW(path, nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
    Report(module != nullptr, "直接载入 DLL 文件", HRESULT_FROM_WIN32(GetLastError()));
    if (!module)
    {
        return;
    }
    typedef HRESULT (STDAPICALLTYPE *PFN_GETCLASSOBJECT)(REFCLSID, REFIID, void **);
    PFN_GETCLASSOBJECT getClassObject = reinterpret_cast<PFN_GETCLASSOBJECT>(GetProcAddress(module, "DllGetClassObject"));
    Report(getClassObject != nullptr, "找到 DllGetClassObject");
    if (!getClassObject)
    {
        return;
    }
    IClassFactory *factory = nullptr;
    Step("DllGetClassObject");
    HRESULT hr = getClassObject(kClsid, IID_IClassFactory, reinterpret_cast<void **>(&factory));
    Report(SUCCEEDED(hr) && factory, "取得类工厂", hr);
    if (factory)
    {
        ITfTextInputProcessorEx *tip = nullptr;
        Step("IClassFactory::CreateInstance");
        hr = factory->CreateInstance(nullptr, IID_ITfTextInputProcessorEx, reinterpret_cast<void **>(&tip));
        Report(SUCCEEDED(hr) && tip, "由类工厂创建文本服务对象", hr);
        if (tip)
        {
            Step("Release");
            tip->Release();
        }
        factory->Release();
    }
}

static void TestActivate()
{
    ITfTextInputProcessorEx *tip = nullptr;
    Step("CoCreateInstance(海峰五笔)");
    HRESULT hr = CoCreateInstance(kClsid, nullptr, CLSCTX_INPROC_SERVER, IID_ITfTextInputProcessorEx, reinterpret_cast<void **>(&tip));
    Report(SUCCEEDED(hr) && tip, "按注册表经 COM 创建文本服务对象", hr);
    if (!tip)
    {
        return;
    }
    ITfThreadMgrEx *threadMgr = nullptr;
    hr = CoCreateInstance(CLSID_TF_ThreadMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfThreadMgrEx, reinterpret_cast<void **>(&threadMgr));
    Report(SUCCEEDED(hr) && threadMgr, "建立 TSF 线程管理器", hr);
    if (threadMgr)
    {
        TfClientId clientId = TF_CLIENTID_NULL;
        Step("ITfThreadMgrEx::ActivateEx");
        hr = threadMgr->ActivateEx(&clientId, TF_TMAE_NOACTIVATETIP);
        Report(SUCCEEDED(hr), "启动线程管理器", hr);
        if (SUCCEEDED(hr))
        {
            Step("文本服务 ActivateEx");
            hr = tip->ActivateEx(threadMgr, clientId, 0);
            Report(SUCCEEDED(hr), "文本服务 ActivateEx", hr);
            Step("文本服务 Deactivate");
            hr = tip->Deactivate();
            Report(SUCCEEDED(hr), "文本服务 Deactivate", hr);
            threadMgr->Deactivate();
        }
        threadMgr->Release();
    }
    tip->Release();
}

static void TestProfile()
{
    ITfInputProcessorProfileMgr *profileMgr = nullptr;
    HRESULT hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER,
                                  IID_ITfInputProcessorProfileMgr, reinterpret_cast<void **>(&profileMgr));
    Report(SUCCEEDED(hr) && profileMgr, "取得键盘配置管理器", hr);
    if (!profileMgr)
    {
        return;
    }
    TF_INPUTPROCESSORPROFILE profile = {};
    Step("GetProfile");
    hr = profileMgr->GetProfile(TF_PROFILETYPE_INPUTPROCESSOR, kLangid, kClsid, kProfile, nullptr, &profile);
    Report(SUCCEEDED(hr), "键盘配置“海峰五笔”已注册", hr);
    if (SUCCEEDED(hr))
    {
        printf("       键盘配置标志 0x%lX（2 为已启用）\n", static_cast<unsigned long>(profile.dwFlags));
        Report((profile.dwFlags & TF_IPP_FLAG_ENABLED) != 0, "键盘配置已启用");
    }

    // 像用户切换输入法那样，让 TSF 在本进程激活海峰五笔
    ITfThreadMgrEx *threadMgr = nullptr;
    hr = CoCreateInstance(CLSID_TF_ThreadMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfThreadMgrEx, reinterpret_cast<void **>(&threadMgr));
    if (SUCCEEDED(hr) && threadMgr)
    {
        TfClientId clientId = TF_CLIENTID_NULL;
        hr = threadMgr->ActivateEx(&clientId, 0);
        if (SUCCEEDED(hr))
        {
            Step("ActivateProfile");
            hr = profileMgr->ActivateProfile(TF_PROFILETYPE_INPUTPROCESSOR, kLangid, kClsid, kProfile, nullptr,
                                             TF_IPPMF_FORPROCESS | TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE);
            Report(SUCCEEDED(hr), "切换到海峰五笔（ActivateProfile）", hr);
            TF_INPUTPROCESSORPROFILE active = {};
            hr = profileMgr->GetActiveProfile(GUID_TFCAT_TIP_KEYBOARD, &active);
            Report(SUCCEEDED(hr) && IsEqualCLSID(active.clsid, kClsid) && IsEqualGUID(active.guidProfile, kProfile),
                   "当前输入法是海峰五笔", hr);
            ITfFunctionProvider *provider = nullptr;
            Step("GetFunctionProvider");
            hr = threadMgr->GetFunctionProvider(kClsid, &provider);
            Report(SUCCEEDED(hr) && provider, "海峰五笔在本线程已激活（取得其功能接口）", hr);
            if (provider)
            {
                provider->Release();
            }
            threadMgr->Deactivate();
        }
        else
        {
            Report(false, "启动线程管理器（切换测试）", hr);
        }
        threadMgr->Release();
    }
    profileMgr->Release();
}

// 每项测试包在结构化异常处理里：输入法崩溃时报告异常码，接着做下一项
static void Guard(void (*test)(), const char *name)
{
    __try
    {
        test();
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        printf("[失败] %s时崩溃，异常 0x%08lX\n", name, static_cast<unsigned long>(GetExceptionCode()));
        g_failed++;
    }
}

static void TestDirectLoadGuarded()
{
    TestDirectLoad(g_dllPath);
}

int wmain(int argc, wchar_t **argv)
{
    setvbuf(stdout, nullptr, _IONBF, 0);
    SetConsoleOutputCP(CP_UTF8);
    printf("本进程 %s，系统 %s\n", ProcessArch(), NativeArch());
    if (argc > 1)
    {
        g_dllPath = argv[1];
        Guard(TestDirectLoadGuarded, "直接载入");
    }
    HRESULT hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    Report(SUCCEEDED(hr), "初始化 COM", hr);
    Guard(TestActivate, "创建、激活");
    Guard(TestProfile, "切换");
    CoUninitialize();
    printf(g_failed ? "有 %d 项失败\n" : "全部通过\n", g_failed);
    return g_failed ? 1 : 0;
}
