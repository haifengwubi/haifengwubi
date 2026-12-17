// hfwb-setup：把“海峰五笔”加进当前用户的键盘列表，或从列表移除。
// 安装程序在注册完输入法 DLL 之后以当前用户身份运行它。
//   hfwb-setup /install     加入键盘列表（并移除早期测试版单独的“海峰五笔98”）
//   hfwb-setup /uninstall   从键盘列表移除

#include <windows.h>

typedef BOOL (WINAPI *PFN_INSTALL_LAYOUT_OR_TIP)(LPCWSTR psz, DWORD dwFlags);
#define ILOT_UNINSTALL 0x00000001

// 0804 为简体中文；大括号里依次是文本服务的 CLSID 和键盘配置的 GUID（见 Globals.cpp）
static const wchar_t kTip[] = L"0804:{88A93C8C-0960-48A2-A4FF-025ED07758B0}{E7DC6532-96BD-46B8-A0A0-56A28F16FF39}";
static const wchar_t kLegacyTip98[] = L"0804:{88A93C8C-0960-48A2-A4FF-025ED07758B0}{4DCCA463-21AE-4CAF-925A-31803140CD24}";

int wmain(int argc, wchar_t **argv)
{
    bool uninstall = argc > 1 && lstrcmpiW(argv[1], L"/uninstall") == 0;
    HMODULE input = LoadLibraryW(L"input.dll");
    if (!input)
    {
        return 2;
    }
    PFN_INSTALL_LAYOUT_OR_TIP installLayoutOrTip =
        reinterpret_cast<PFN_INSTALL_LAYOUT_OR_TIP>(GetProcAddress(input, "InstallLayoutOrTip"));
    if (!installLayoutOrTip)
    {
        FreeLibrary(input);
        return 3;
    }
    installLayoutOrTip(kLegacyTip98, ILOT_UNINSTALL);   // 列表里没有时会失败，不必理会
    BOOL ok = installLayoutOrTip(kTip, uninstall ? ILOT_UNINSTALL : 0);
    FreeLibrary(input);
    return ok ? 0 : 1;
}
