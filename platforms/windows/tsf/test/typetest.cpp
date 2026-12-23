// hfwb-typetest：真的打字，核对最后上屏的字（CI 用，不随安装包发布）。先装好海峰五笔，再运行：
//
//   hfwb-typetest           经 TSF 直接交键。软件交键的办法有好几种，逐种打一遍
//   hfwb-typetest window    开一个窗口，真的按键，打进普通编辑框和 RichEdit
//
// 软件交键的办法：按微软的规定，软件先问输入法收不收（TestKeyDown），说收才正式交来（KeyDown）；说不收，
// 这个键就归软件自己处理，不再交来（记事本、WPS 表格都是这样）。也有不问就交的（Chrome、Edge）。
// 问过以后不管收不收都交的、连问几声的，规定里不该有，也一并测。不论哪种，打出来的字都应该一样。
//
// 按键的写法：直接写字符；{K0} 至 {K9} 是小键盘的数字，{K.} {K/} {K*} {K-} {K+} 是小键盘的符号，
// {LB} {RB} 是花括号，另有 {BS} {ENTER} {ESC} {LEFT} {CAPS} {SHIFT}（单按一下）{FULL}（Shift+空格，切换全半角）。
//
// 全部通过返回 0，有不对的返回 1；测不了的，如取不到前台窗口、打字中途别的窗口跑到了前面，返回 2。

#include <windows.h>
#include <msctf.h>
#include <textstor.h>
#include <stdio.h>
#include <string>
#include <vector>

static const CLSID kClsid = { 0x88a93c8c, 0x0960, 0x48a2, { 0xa4, 0xff, 0x02, 0x5e, 0xd0, 0x77, 0x58, 0xb0 } };
static const GUID kProfile = { 0xe7dc6532, 0x96bd, 0x46b8, { 0xa0, 0xa0, 0x56, 0xa2, 0x8f, 0x16, 0xff, 0x39 } };
static const LANGID kLangid = 0x0804;

static int g_failed = 0;

static std::string Utf8(const std::wstring &s)
{
    std::string out(s.size() * 3 + 1, '\0');
    int n = WideCharToMultiByte(CP_UTF8, 0, s.c_str(), static_cast<int>(s.size()), &out[0], static_cast<int>(out.size()), nullptr, nullptr);
    out.resize(n > 0 ? n : 0);
    return out;
}

static void Report(bool ok, const std::string &what)
{
    printf("%s %s\n", ok ? "[通过]" : "[失败]", what.c_str());
    if (!ok)
    {
        g_failed++;
    }
}

static void Pump(DWORD ms)
{
    ULONGLONG until = GetTickCount64() + ms;
    do
    {
        MSG msg;
        while (PeekMessageW(&msg, nullptr, 0, 0, PM_REMOVE))
        {
            TranslateMessage(&msg);
            DispatchMessageW(&msg);
        }
        Sleep(1);
    } while (GetTickCount64() < until);
}

//
// 前台窗口。TSF 只把按键交给前台窗口的输入法，别的窗口跑到前面，这一趟就不算
//

static HWND g_window = nullptr;
static bool g_deactivated = false;

static LRESULT CALLBACK WndProc(HWND hwnd, UINT message, WPARAM wParam, LPARAM lParam)
{
    if (message == WM_ACTIVATE && LOWORD(wParam) == WA_INACTIVE)
    {
        g_deactivated = true;
    }
    return DefWindowProcW(hwnd, message, wParam, lParam);
}

static bool Interrupted()
{
    return g_deactivated || GetForegroundWindow() != g_window;
}

//
// 按键
//

struct Key
{
    UINT vk;
    bool shift;
    bool extended;
};

static bool ParseKeys(const wchar_t *text, std::vector<Key> *keys)
{
    static const struct { const wchar_t *name; Key key; } kNamed[] = {
        { L"K.", { VK_DECIMAL, false, false } }, { L"K/", { VK_DIVIDE, false, true } }, { L"K*", { VK_MULTIPLY, false, false } },
        { L"K-", { VK_SUBTRACT, false, false } }, { L"K+", { VK_ADD, false, false } },
        { L"LB", { VK_OEM_4, true, false } }, { L"RB", { VK_OEM_6, true, false } },
        { L"BS", { VK_BACK, false, false } }, { L"ENTER", { VK_RETURN, false, false } }, { L"ESC", { VK_ESCAPE, false, false } },
        { L"LEFT", { VK_LEFT, false, true } }, { L"SHIFT", { VK_SHIFT, false, false } }, { L"FULL", { VK_SPACE, true, false } },
        { L"CAPS", { VK_CAPITAL, false, false } },
    };
    // 美式键盘，每行是一个键上的两个字符：不按 Shift 的、按着 Shift 的
    static const struct { wchar_t plain; wchar_t shifted; UINT vk; } kKeys[] = {
        { L'1', L'!', '1' }, { L'2', L'@', '2' }, { L'3', L'#', '3' }, { L'4', L'$', '4' }, { L'5', L'%', '5' },
        { L'6', L'^', '6' }, { L'7', L'&', '7' }, { L'8', L'*', '8' }, { L'9', L'(', '9' }, { L'0', L')', '0' },
        { L'-', L'_', VK_OEM_MINUS }, { L'=', L'+', VK_OEM_PLUS }, { L'[', L'{', VK_OEM_4 }, { L']', L'}', VK_OEM_6 },
        { L'\\', L'|', VK_OEM_5 }, { L';', L':', VK_OEM_1 }, { L'\'', L'"', VK_OEM_7 }, { L'`', L'~', VK_OEM_3 },
        { L',', L'<', VK_OEM_COMMA }, { L'.', L'>', VK_OEM_PERIOD }, { L'/', L'?', VK_OEM_2 }, { L' ', L' ', VK_SPACE },
    };
    for (const wchar_t *p = text; *p; p++)
    {
        bool found = false;
        if (*p == L'{')
        {
            const wchar_t *close = wcschr(p, L'}');
            if (!close)
            {
                return false;
            }
            std::wstring name(p + 1, close);
            p = close;
            if (name.size() == 2 && name[0] == L'K' && name[1] >= L'0' && name[1] <= L'9')
            {
                keys->push_back(Key{ static_cast<UINT>(VK_NUMPAD0 + (name[1] - L'0')), false, false });
                found = true;
            }
            for (const auto &k : kNamed)
            {
                if (!found && name == k.name)
                {
                    keys->push_back(k.key);
                    found = true;
                }
            }
        }
        else if ((*p >= L'a' && *p <= L'z') || (*p >= L'A' && *p <= L'Z'))
        {
            bool isUpper = *p <= L'Z';
            keys->push_back(Key{ static_cast<UINT>(isUpper ? *p : *p - L'a' + L'A'), isUpper, false });
            found = true;
        }
        else
        {
            for (const auto &k : kKeys)
            {
                if (!found && (*p == k.plain || *p == k.shifted))
                {
                    keys->push_back(Key{ k.vk, *p != k.plain, false });
                    found = true;
                }
            }
        }
        if (!found)
        {
            return false;
        }
    }
    return true;
}

static LPARAM KeyLParam(const Key &key, bool down)
{
    UINT scan = MapVirtualKeyW(key.vk, MAPVK_VK_TO_VSC);
    LPARAM l = 1 | (static_cast<LPARAM>(scan) << 16) | (key.extended ? 0x01000000 : 0);
    return down ? l : (l | static_cast<LPARAM>(0xC0000000u));
}

//
// 要核对的打字
//

struct Case
{
    const wchar_t *keys;
    const wchar_t *expect;
    const char *what;
};

static const Case kCases[] = {
    { L"g ",                                    L"一",         "空格上屏" },
    { L"ylyi",                                  L"为",         "四码唯一，自动上屏" },
    { L"khlgg ",                                L"中国一",     "第五码顶字" },
    { L"gg2",                                   L"环",         "数字选字" },
    { L"gg{BS} ",                               L"一",         "退格去掉一码" },
    { L"g{ESC}",                                L"",           "Esc 清除" },
    { L"g{ENTER}",                              L"g",          "回车上屏编码字母" },
    { L"{SHIFT}abc,.{SHIFT}g ",                 L"abc,.一",    "单按 Shift 切换中英文" },
    { L"{CAPS}abc{CAPS}g ",                     L"ABC一",      "大写锁定时，字母直接出大写英文" },
    { L"{CAPS}aBc,D.{CAPS}g ,",                 L"AbC,d.一，", "大写锁定时，按着 Shift 出小写，标点出英文的，关掉又出中文的" },
    { L"{CAPS}a!?:;\"'<>$^_\\/[]{CAPS}vb!",      L"A!?:;\"'<>$^_\\/[]好！", "大写锁定时，各种标点都出英文的" },
    { L"vb{CAPS},{CAPS}g ",                     L"好,一",      "大写锁定时，打着编码按标点，先上屏首选" },
    { L"vb{CAPS};'{CAPS}g ",                    L"好;'一",     "大写锁定时，分号、引号也是标点，不选候选" },
    { L"vb{CAPS}1{CAPS}g ",                     L"好一",       "大写锁定时，数字照旧选候选" },
    { L"iP{CAPS}ad.{CAPS}g ",                   L"iPAD.一",    "英文串打到一半按大写锁定，也接着打" },
    { L"iOS g ",                                L"iOS一",      "打着编码按大写字母，转成英文接着打，空格整串上屏" },
    { L"iPhone g ",                             L"iPhone一",   "英文串大小写、长短不限" },
    { L"Python g ",                             L"Python一",   "大写字母开头的也一样" },
    { L"macOS{ENTER}g ",                        L"macOS一",    "回车也是整串上屏" },
    { L"iPhone15",                              L"iPhone15",   "按数字，先把整串上屏" },
    { L"iOS{K1}{K7}{K.}{K2}",                   L"iOS17.2",    "按小键盘的数字也一样" },
    { L"GPT4.5",                                L"GPT4.5",     "英文串后面打小数" },
    { L"Word,g ",                               L"Word，一",   "按标点，先把整串上屏" },
    { L"Wi-Fi g ",                              L"Wi-Fi一",    "按减号，先把整串上屏" },
    { L"gO{BS} ",                               L"一",         "大写字母删完了，又回到编码" },
    { L"aabqG{BS}{BS}{BS}{BS}{BS}g ",           L"一",         "回到没有候选的编码，再一直删到空" },
    { L"G{BS}g ",                               L"一",         "英文串删到空" },
    { L"iPhone{ESC}g ",                         L"一",         "Esc 清除整串" },
    { L"iPad{SHIFT}pro{SHIFT}g ",               L"iPadpro一",  "单按 Shift，整串上屏，再切换" },
    { L"m{CAPS}rna{CAPS}g ",                    L"mRNA一",     "大写锁定时，编码字母原样上屏，字母直接出" },
    { L"xtgxC g ",                              L"维生素C一",  "打满四码接着打大写字母，先上屏首选，字母另起一串" },
    { L"xtgx{CAPS}c{CAPS}g ",                   L"维生素C一",  "用大写锁定打也一样" },
    { L"aabqG g ",                              L"aabqG一",    "打满四码、没有候选的，编码字母并进英文串" },
    { L"19.6",                                  L"19.6",       "数字后的句点出小数点" },
    { L"{K1}{K9}{K.}{K6}",                      L"19.6",       "小键盘的数字、小数点" },
    { L"{K.}{K5}",                              L".5",         "小键盘的小数点打头" },
    { L"19{K.}6",                               L"19.6",       "主键盘的数字，小键盘的小数点" },
    { L"{K1}{K9}.{K6}",                         L"19.6",       "小键盘的数字，主键盘的句点" },
    { L"1,234.50",                              L"1,234.50",   "数字后的逗号、句点保持英文" },
    { L"12:30",                                 L"12:30",      "数字后的冒号保持英文" },
    { L"3..",                                   L"3.。",       "小数点后面再打句点，出句号" },
    { L"g .",                                   L"一。",       "汉字后的句点出句号" },
    { L"g1.",                                   L"一。",       "数字用来选字时，后面的句点出句号" },
    { L"5{BS}.",                                L"。",         "数字删掉以后，句点出句号" },
    { L"g 3.5",                                 L"一3.5",      "汉字后面打小数" },
    { L"{SHIFT}5{SHIFT}.",                      L"5.",         "英文状态下打的数字也认得" },
    { L"{K1}{K/}{K2}{K*}{K3}{K-}{K4}{K+}{K5}",  L"1/2*3-4+5",  "小键盘的加减乘除" },
    { L"<<>>",                                  L"《〈〉》",   "书名号按层次出" },
    { L"vb7{K2}",                               L"婀",         "没有这么多候选的数字键不理会，小键盘的数字也能选字" },
    { L"{FULL}vb/1{FULL}2",                     L"好／１2",    "全角状态" },
};

// 打着编码按标点、符号：先上屏首选，再出标点；没有中文形式的，或者标点设成了半角的，原样出
static const struct { const wchar_t *keys; const wchar_t *chinese; const wchar_t *ascii; } kSymbols[] = {
    { L"!", L"！", L"!" }, { L"@", L"@", L"@" }, { L"#", L"#", L"#" }, { L"$", L"￥", L"$" }, { L"%", L"%", L"%" },
    { L"^", L"……", L"^" }, { L"&", L"&", L"&" }, { L"*", L"*", L"*" }, { L"(", L"（", L"(" }, { L")", L"）", L")" },
    { L"_", L"——", L"_" }, { L"+", L"+", L"+" }, { L"[", L"【", L"[" }, { L"]", L"】", L"]" }, { L"{LB}", L"「", L"{" },
    { L"{RB}", L"」", L"}" }, { L"\\", L"、", L"\\" }, { L"|", L"|", L"|" }, { L";", L"；", L";" }, { L":", L"：", L":" },
    { L"''", L"‘’", L"''" }, { L"\"\"", L"“”", L"\"\"" }, { L"`", L"·", L"`" }, { L"~", L"～", L"~" }, { L",", L"，", L"," },
    { L".", L"。", L"." }, { L"<>", L"《》", L"<>" }, { L"/", L"/", L"/" }, { L"?", L"？", L"?" },
    { L"{K/}", L"/", L"/" }, { L"{K*}", L"*", L"*" }, { L"{K-}", L"-", L"-" }, { L"{K+}", L"+", L"+" }, { L"{K.}", L".", L"." },
};

// 改了设置再打
static const struct { const wchar_t *setting; DWORD value; Case c; } kSettingCases[] = {
    { L"WildcardZ", 0,         { L"g z{BS}g ",                    L"一一",        "关掉 Z 键万能查询，z 没有候选" } },
    { L"TopCommit", 0,         { L"xtgxC g ",                     L"xtgxC一",     "关掉第五码顶字，满四码的编码字母也并进英文串" } },
    { L"EnterClears", 1,       { L"g{ENTER}iPhone{ENTER}g ",      L"iPhone一",    "回车设成清除编码，英文串仍然上屏" } },
    { L"SwitchCommitsCode", 0, { L"g{SHIFT}a{SHIFT}iPad{SHIFT}{SHIFT}g ", L"aiPad一", "切换时设成清除编码，英文串仍然上屏" } },
};

// 逐项打字。type 清空文字、照着按键、交回上屏的字
template <class Type>
static void RunCase(Type type, const Case &c)
{
    std::vector<Key> keys;
    std::wstring got = ParseKeys(c.keys, &keys) ? type(keys) : L"（看不懂的按键）";
    if (!Interrupted())
    {
        Report(got == c.expect, std::string(c.what) + "：" + Utf8(c.keys) + " 出“" + Utf8(got) + "”"
            + (got == c.expect ? "" : "，应该是“" + Utf8(c.expect) + "”"));
    }
}

template <class Type>
static void RunCases(Type type, bool isRealKeys, bool isHalfWidth)
{
    if (!isHalfWidth)
    {
        for (const Case &c : kCases)
        {
            if (!isRealKeys && wcsstr(c.keys, L"{FULL}"))
            {
                continue;   // 直接交键时，系统认不出 Shift+空格 这样的组合键
            }
            RunCase(type, c);
            if (Interrupted())
            {
                return;
            }
        }
    }
    int wrong = 0;
    for (const auto &symbol : kSymbols)
    {
        std::vector<Key> keys;
        std::wstring text = std::wstring(L"vb") + symbol.keys;
        std::wstring expect = std::wstring(L"好") + (isHalfWidth ? symbol.ascii : symbol.chinese);
        std::wstring got = ParseKeys(text.c_str(), &keys) ? type(keys) : L"（看不懂的按键）";
        if (Interrupted())
        {
            return;
        }
        if (got != expect)
        {
            Report(false, "打着编码按 " + Utf8(symbol.keys) + "：出“" + Utf8(got) + "”，应该是“" + Utf8(expect) + "”");
            wrong++;
        }
    }
    Report(wrong == 0, "打着编码按标点、符号，" + std::to_string(ARRAYSIZE(kSymbols)) + " 种" + (isHalfWidth ? "（标点设成半角）" : "")
        + (wrong ? "，不对的有 " + std::to_string(wrong) + " 种" : "，都是先上屏首选再出符号"));
}

// 改一项设置，用完放回原来的。输入法至多每秒重读一次设置
class Setting
{
public:
    Setting(const wchar_t *name, DWORD value) : _name(name)
    {
        DWORD size = sizeof(_previous);
        _hadPrevious = RegGetValueW(HKEY_CURRENT_USER, kPath, _name, RRF_RT_REG_DWORD, nullptr, &_previous, &size) == ERROR_SUCCESS;
        RegSetKeyValueW(HKEY_CURRENT_USER, kPath, _name, REG_DWORD, &value, sizeof(value));
        Pump(1500);
    }
    ~Setting()
    {
        if (_hadPrevious)
        {
            RegSetKeyValueW(HKEY_CURRENT_USER, kPath, _name, REG_DWORD, &_previous, sizeof(_previous));
        }
        else
        {
            RegDeleteKeyValueW(HKEY_CURRENT_USER, kPath, _name);
        }
        Pump(1500);
    }

private:
    static constexpr const wchar_t *kPath = L"Software\\HaifengWubi";
    const wchar_t *_name;
    DWORD _previous = 0;
    bool _hadPrevious = false;
};

template <class Type>
static void RunSettingCases(Type type)
{
    printf("----- 改了设置再打 -----\n");
    for (const auto &s : kSettingCases)
    {
        if (Interrupted())
        {
            return;
        }
        Setting setting(s.setting, s.value);
        RunCase(type, s.c);
    }
}

//
// 自己处理文字的软件（ITextStoreACP），文字都在内存里
//

class TextStore : public ITextStoreACP, public ITfContextOwnerCompositionSink
{
public:
    std::wstring text;
    LONG start = 0;
    LONG end = 0;

    // 软件自己改文字，改完告诉输入法
    void Replace(LONG from, LONG to, const std::wstring &with)
    {
        TS_TEXTCHANGE change = { from, to, from + static_cast<LONG>(with.size()) };
        text.replace(from, to - from, with);
        start = end = change.acpNewEnd;
        if (_sink)
        {
            _sink->OnTextChange(0, &change);
            _sink->OnSelectionChange();
        }
    }

    void MoveTo(LONG pos)
    {
        start = end = pos;
        if (_sink)
        {
            _sink->OnSelectionChange();
        }
    }

    // IUnknown（对象一直活到程序结束，不计数）
    STDMETHODIMP QueryInterface(REFIID riid, void **ppv) override
    {
        if (!ppv)
        {
            return E_INVALIDARG;
        }
        *ppv = nullptr;
        if (IsEqualIID(riid, IID_IUnknown) || IsEqualIID(riid, IID_ITextStoreACP))
        {
            *ppv = static_cast<ITextStoreACP *>(this);
        }
        else if (IsEqualIID(riid, IID_ITfContextOwnerCompositionSink))
        {
            *ppv = static_cast<ITfContextOwnerCompositionSink *>(this);
        }
        return *ppv ? S_OK : E_NOINTERFACE;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return 2; }
    STDMETHODIMP_(ULONG) Release() override { return 1; }

    // ITfContextOwnerCompositionSink
    STDMETHODIMP OnStartComposition(ITfCompositionView *, BOOL *pfOk) override { *pfOk = TRUE; return S_OK; }
    STDMETHODIMP OnUpdateComposition(ITfCompositionView *, ITfRange *) override { return S_OK; }
    STDMETHODIMP OnEndComposition(ITfCompositionView *) override { return S_OK; }

    // ITextStoreACP
    STDMETHODIMP AdviseSink(REFIID riid, IUnknown *punk, DWORD) override
    {
        if (!IsEqualIID(riid, IID_ITextStoreACPSink) || !punk)
        {
            return E_INVALIDARG;
        }
        if (_sink)
        {
            _sink->Release();
            _sink = nullptr;
        }
        return punk->QueryInterface(IID_ITextStoreACPSink, reinterpret_cast<void **>(&_sink));
    }
    STDMETHODIMP UnadviseSink(IUnknown *) override
    {
        if (_sink)
        {
            _sink->Release();
            _sink = nullptr;
        }
        return S_OK;
    }
    STDMETHODIMP RequestLock(DWORD flags, HRESULT *phrSession) override
    {
        if (!_sink || !phrSession)
        {
            return E_UNEXPECTED;
        }
        if (_lock)
        {
            if ((flags & TS_LF_SYNC) || (_lock & TS_LF_READWRITE) == TS_LF_READWRITE)
            {
                *phrSession = TS_E_SYNCHRONOUS;
            }
            else
            {
                _upgrade = true;
                *phrSession = TS_S_ASYNC;
            }
            return S_OK;
        }
        _lock = flags;
        *phrSession = _sink->OnLockGranted(flags);
        while (_upgrade)
        {
            _upgrade = false;
            _lock = TS_LF_READWRITE;
            _sink->OnLockGranted(TS_LF_READWRITE);
        }
        _lock = 0;
        return S_OK;
    }
    STDMETHODIMP GetStatus(TS_STATUS *pdcs) override
    {
        pdcs->dwDynamicFlags = 0;
        pdcs->dwStaticFlags = TS_SS_NOHIDDENTEXT;
        return S_OK;
    }
    STDMETHODIMP QueryInsert(LONG from, LONG to, ULONG, LONG *pfrom, LONG *pto) override
    {
        *pfrom = from;
        *pto = to;
        return S_OK;
    }
    STDMETHODIMP GetSelection(ULONG, ULONG count, TS_SELECTION_ACP *selection, ULONG *fetched) override
    {
        *fetched = 0;
        if (count == 0)
        {
            return S_OK;
        }
        selection[0].acpStart = start;
        selection[0].acpEnd = end;
        selection[0].style.ase = TS_AE_END;
        selection[0].style.fInterimChar = FALSE;
        *fetched = 1;
        return S_OK;
    }
    STDMETHODIMP SetSelection(ULONG count, const TS_SELECTION_ACP *selection) override
    {
        if (count != 1 || selection[0].acpStart < 0 || selection[0].acpEnd > static_cast<LONG>(text.size()) || selection[0].acpStart > selection[0].acpEnd)
        {
            return TS_E_INVALIDPOS;
        }
        start = selection[0].acpStart;
        end = selection[0].acpEnd;
        return S_OK;
    }
    STDMETHODIMP GetText(LONG from, LONG to, WCHAR *plain, ULONG plainReq, ULONG *plainRet, TS_RUNINFO *runs, ULONG runReq, ULONG *runRet, LONG *next) override
    {
        LONG length = static_cast<LONG>(text.size());
        if (to == -1)
        {
            to = length;
        }
        if (from < 0 || from > to || to > length)
        {
            return TS_E_INVALIDPOS;
        }
        ULONG n = static_cast<ULONG>(to - from);
        if (plainReq > 0 && n > plainReq)
        {
            n = plainReq;
        }
        if (plainReq > 0 && plain)
        {
            memcpy(plain, text.data() + from, n * sizeof(WCHAR));
        }
        if (plainRet)
        {
            *plainRet = plainReq > 0 ? n : 0;
        }
        if (runRet)
        {
            *runRet = 0;
        }
        if (runReq > 0 && runs && n > 0)
        {
            runs[0].uCount = n;
            runs[0].type = TS_RT_PLAIN;
            *runRet = 1;
        }
        if (next)
        {
            *next = from + static_cast<LONG>(n);
        }
        return S_OK;
    }
    STDMETHODIMP SetText(DWORD, LONG from, LONG to, const WCHAR *with, ULONG count, TS_TEXTCHANGE *change) override
    {
        if (from < 0 || from > to || to > static_cast<LONG>(text.size()))
        {
            return TS_E_INVALIDPOS;
        }
        text.replace(from, to - from, std::wstring(with ? with : L"", count));
        start = from;
        end = from + static_cast<LONG>(count);
        if (change)
        {
            change->acpStart = from;
            change->acpOldEnd = to;
            change->acpNewEnd = end;
        }
        return S_OK;
    }
    STDMETHODIMP GetFormattedText(LONG, LONG, IDataObject **) override { return E_NOTIMPL; }
    STDMETHODIMP GetEmbedded(LONG, REFGUID, REFIID, IUnknown **) override { return E_NOTIMPL; }
    STDMETHODIMP QueryInsertEmbedded(const GUID *, const FORMATETC *, BOOL *insertable) override { *insertable = FALSE; return S_OK; }
    STDMETHODIMP InsertEmbedded(DWORD, LONG, LONG, IDataObject *, TS_TEXTCHANGE *) override { return E_NOTIMPL; }
    STDMETHODIMP InsertTextAtSelection(DWORD flags, const WCHAR *with, ULONG count, LONG *pfrom, LONG *pto, TS_TEXTCHANGE *change) override
    {
        LONG from = start, to = end;
        if (flags & TS_IAS_QUERYONLY)
        {
            if (pfrom) *pfrom = from;
            if (pto) *pto = to;
            return S_OK;
        }
        HRESULT hr = SetText(0, from, to, with, count, change);
        if (SUCCEEDED(hr) && !(flags & TS_IAS_NOQUERY))
        {
            if (pfrom) *pfrom = start;
            if (pto) *pto = end;
        }
        return hr;
    }
    STDMETHODIMP InsertEmbeddedAtSelection(DWORD, IDataObject *, LONG *, LONG *, TS_TEXTCHANGE *) override { return E_NOTIMPL; }
    STDMETHODIMP RequestSupportedAttrs(DWORD, ULONG, const TS_ATTRID *) override { return S_OK; }
    STDMETHODIMP RequestAttrsAtPosition(LONG, ULONG, const TS_ATTRID *, DWORD) override { return S_OK; }
    STDMETHODIMP RequestAttrsTransitioningAtPosition(LONG, ULONG, const TS_ATTRID *, DWORD) override { return S_OK; }
    STDMETHODIMP FindNextAttrTransition(LONG, LONG, ULONG, const TS_ATTRID *, DWORD, LONG *, BOOL *, LONG *) override { return E_NOTIMPL; }
    STDMETHODIMP RetrieveRequestedAttrs(ULONG, TS_ATTRVAL *, ULONG *fetched) override { *fetched = 0; return S_OK; }
    STDMETHODIMP GetEndACP(LONG *pos) override { *pos = static_cast<LONG>(text.size()); return S_OK; }
    STDMETHODIMP GetActiveView(TsViewCookie *view) override { *view = 1; return S_OK; }
    STDMETHODIMP GetACPFromPoint(TsViewCookie, const POINT *, DWORD, LONG *) override { return E_NOTIMPL; }
    STDMETHODIMP GetTextExt(TsViewCookie, LONG, LONG, RECT *rect, BOOL *clipped) override
    {
        SetRect(rect, 200, 200, 210, 220);
        *clipped = FALSE;
        return S_OK;
    }
    STDMETHODIMP GetScreenExt(TsViewCookie, RECT *rect) override { SetRect(rect, 100, 100, 700, 500); return S_OK; }
    STDMETHODIMP GetWnd(TsViewCookie, HWND *hwnd) override { *hwnd = g_window; return S_OK; }

private:
    ITextStoreACPSink *_sink = nullptr;
    DWORD _lock = 0;
    bool _upgrade = false;
};

enum Route
{
    ROUTE_CONTRACT,
    ROUTE_NO_ASK,
    ROUTE_ALWAYS,
    ROUTE_ASK_TWICE,
    ROUTE_ASK_TWICE_ALWAYS,
};

static const struct { Route route; const char *name; } kRoutes[] = {
    { ROUTE_CONTRACT, "先问，说不收就不再交" },
    { ROUTE_NO_ASK, "不问就交" },
    { ROUTE_ALWAYS, "问过以后，收不收都交" },
    { ROUTE_ASK_TWICE, "连问两声，说不收就不再交" },
    { ROUTE_ASK_TWICE_ALWAYS, "连问两声，收不收都交" },
};

class DirectTyper
{
public:
    DirectTyper(ITfKeystrokeMgr *mgr, TextStore *store, Route route) : _mgr(mgr), _store(store), _route(route) {}

    void Type(const std::vector<Key> &keys)
    {
        for (const Key &key : keys)
        {
            if (key.shift)
            {
                Stroke(Key{ VK_SHIFT, false, false }, true);
            }
            Stroke(key, true);
            Stroke(key, false);
            if (key.shift)
            {
                Stroke(Key{ VK_SHIFT, false, false }, false);
            }
            Pump(2);
        }
    }

private:
    static void SetKeyState(UINT vk, bool down)
    {
        BYTE state[256] = {};
        GetKeyboardState(state);
        BYTE locked = state[vk] & 1;
        if (vk == VK_CAPITAL && down)
        {
            locked ^= 1;
        }
        state[vk] = (down ? 0x80 : 0) | (vk == VK_CAPITAL ? locked : 0);
        if (vk == VK_SHIFT)
        {
            state[VK_LSHIFT] = state[vk];
        }
        SetKeyboardState(state);
    }

    void Stroke(const Key &key, bool down)
    {
        SetKeyState(key.vk, down);
        LPARAM lParam = KeyLParam(key, down);
        BOOL eaten = FALSE;
        int asks = (_route == ROUTE_NO_ASK) ? 0 : (_route == ROUTE_ASK_TWICE || _route == ROUTE_ASK_TWICE_ALWAYS) ? 2 : 1;
        bool always = _route == ROUTE_NO_ASK || _route == ROUTE_ALWAYS || _route == ROUTE_ASK_TWICE_ALWAYS;
        for (int i = 0; i < asks; i++)
        {
            down ? _mgr->TestKeyDown(key.vk, lParam, &eaten) : _mgr->TestKeyUp(key.vk, lParam, &eaten);
        }
        if (eaten || always)
        {
            down ? _mgr->KeyDown(key.vk, lParam, &eaten) : _mgr->KeyUp(key.vk, lParam, &eaten);
        }
        if (down && !eaten)
        {
            AppHandles(key);
        }
    }

    // 输入法不收的键，软件自己处理
    void AppHandles(const Key &key)
    {
        LONG pos = _store->start;
        if (key.vk == VK_LEFT || key.vk == VK_RIGHT)
        {
            LONG to = pos + (key.vk == VK_LEFT ? -1 : 1);
            if (to >= 0 && to <= static_cast<LONG>(_store->text.size()))
            {
                _store->MoveTo(to);
            }
            return;
        }
        BYTE state[256] = {};
        GetKeyboardState(state);
        WCHAR ch[4] = {};
        if (ToUnicode(key.vk, MapVirtualKeyW(key.vk, MAPVK_VK_TO_VSC), state, ch, 4, 0) != 1)
        {
            return;
        }
        if (ch[0] == L'\b')
        {
            if (pos > 0)
            {
                _store->Replace(pos - 1, pos, L"");
            }
        }
        else if (ch[0] >= 0x20)
        {
            _store->Replace(_store->start, _store->end, std::wstring(1, ch[0]));
        }
    }

    ITfKeystrokeMgr *_mgr;
    TextStore *_store;
    Route _route;
};

//
// 真的按键
//

static void SendStroke(UINT vk, bool extended, bool down)
{
    INPUT input = {};
    input.type = INPUT_KEYBOARD;
    input.ki.wVk = static_cast<WORD>(vk);
    input.ki.wScan = static_cast<WORD>(MapVirtualKeyW(vk, MAPVK_VK_TO_VSC));
    input.ki.dwFlags = (extended ? KEYEVENTF_EXTENDEDKEY : 0) | (down ? 0 : KEYEVENTF_KEYUP);
    SendInput(1, &input, sizeof(input));
}

static void SendKeys(const std::vector<Key> &keys)
{
    for (const Key &key : keys)
    {
        if (key.shift) SendStroke(VK_SHIFT, false, true);
        SendStroke(key.vk, key.extended, true);
        Pump(10);
        SendStroke(key.vk, key.extended, false);
        if (key.shift) SendStroke(VK_SHIFT, false, false);
        Pump(20);
    }
}

static std::wstring WindowText(HWND hwnd)
{
    int n = GetWindowTextLengthW(hwnd);
    std::wstring s(n + 1, L'\0');
    n = GetWindowTextW(hwnd, &s[0], n + 1);
    s.resize(n);
    return s;
}

//
// 切换到海峰五笔
//

static HRESULT ActivateHaifeng(DWORD flags)
{
    ITfInputProcessorProfileMgr *profileMgr = nullptr;
    HRESULT hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER, IID_ITfInputProcessorProfileMgr, reinterpret_cast<void **>(&profileMgr));
    if (FAILED(hr))
    {
        return hr;
    }
    hr = profileMgr->ActivateProfile(TF_PROFILETYPE_INPUTPROCESSOR, kLangid, kClsid, kProfile, nullptr, flags | TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE);
    profileMgr->Release();
    return hr;
}

static bool HaifengActive(ITfThreadMgrEx *threadMgr)
{
    ITfFunctionProvider *provider = nullptr;
    HRESULT hr = threadMgr->GetFunctionProvider(kClsid, &provider);
    if (provider)
    {
        provider->Release();
    }
    return SUCCEEDED(hr) && provider;
}

static long CompartmentValue(IUnknown *owner, REFGUID guid)
{
    long value = -1;
    ITfCompartmentMgr *mgr = nullptr;
    if (owner && SUCCEEDED(owner->QueryInterface(IID_ITfCompartmentMgr, reinterpret_cast<void **>(&mgr))))
    {
        ITfCompartment *compartment = nullptr;
        if (SUCCEEDED(mgr->GetCompartment(guid, &compartment)))
        {
            VARIANT var;
            VariantInit(&var);
            if (compartment->GetValue(&var) == S_OK && var.vt == VT_I4)
            {
                value = var.lVal;
            }
            compartment->Release();
        }
        mgr->Release();
    }
    return value;
}

// 开一个窗口，放到最前面。给了文档的，窗口拿到焦点时，系统就把焦点交给这个文档
static HWND CreateFrontWindow(ITfThreadMgr *threadMgr, ITfDocumentMgr *docMgr)
{
    WNDCLASSW wc = {};
    wc.lpfnWndProc = WndProc;
    wc.hInstance = GetModuleHandleW(nullptr);
    wc.lpszClassName = L"hfwb-typetest";
    wc.hbrBackground = reinterpret_cast<HBRUSH>(COLOR_WINDOW + 1);
    RegisterClassW(&wc);
    HWND hwnd = CreateWindowExW(0, wc.lpszClassName, L"hfwb-typetest", WS_OVERLAPPEDWINDOW, 100, 100, 640, 360, nullptr, nullptr, wc.hInstance, nullptr);
    g_window = hwnd;
    if (docMgr)
    {
        ITfDocumentMgr *previous = nullptr;
        threadMgr->AssociateFocus(hwnd, docMgr, &previous);
        if (previous)
        {
            previous->Release();
        }
    }
    ShowWindow(hwnd, SW_SHOWNORMAL);
    for (int i = 0; i < 20 && GetForegroundWindow() != hwnd; i++)
    {
        SendStroke(VK_ESCAPE, false, true);     // 开始菜单开着的话，先收起来
        SendStroke(VK_ESCAPE, false, false);
        // 系统不让后台程序抢前台；先按一下 Alt，就让了
        SendStroke(VK_MENU, false, true);
        SendStroke(VK_MENU, false, false);
        SetForegroundWindow(hwnd);
        Pump(100);
    }
    if (GetForegroundWindow() == hwnd)
    {
        if (GetKeyState(VK_CAPITAL) & 1)    // 上一趟打到一半作废的，可能还锁着大写
        {
            SendStroke(VK_CAPITAL, false, true);
            SendStroke(VK_CAPITAL, false, false);
            Pump(100);
        }
        g_deactivated = false;
        return hwnd;
    }
    HWND front = GetForegroundWindow();
    wchar_t cls[100] = {};
    if (front)
    {
        GetClassNameW(front, cls, ARRAYSIZE(cls));
    }
    printf("取不到前台窗口，打字测不了。现在的前台：类 %s，标题 %s\n", Utf8(cls).c_str(), front ? Utf8(WindowText(front)).c_str() : "");
    DestroyWindow(hwnd);
    return nullptr;
}

static int TestDirect()
{
    // 照 Chrome 的次序：先激活 TSF 和输入法，再出窗口。窗口刚拿到焦点时，系统会把转换模式清成 0，输入法不该跟着变成英文
    ITfThreadMgrEx *threadMgr = nullptr;
    HRESULT hr = CoCreateInstance(CLSID_TF_ThreadMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfThreadMgrEx, reinterpret_cast<void **>(&threadMgr));
    TfClientId clientId = TF_CLIENTID_NULL;
    if (FAILED(hr) || FAILED(threadMgr->ActivateEx(&clientId, 0)))
    {
        printf("取不到 TSF 线程管理器（0x%08lX）\n", static_cast<unsigned long>(hr));
        return 2;
    }
    ITfTextInputProcessorEx *tip = nullptr;
    hr = ActivateHaifeng(TF_IPPMF_FORSESSION);    // 只换本进程的，窗口拿到焦点时又会被系统换回去
    Pump(500);
    if (FAILED(hr) || !HaifengActive(threadMgr))
    {
        // 键盘配置管理不可用，就自己建一个文本服务对象来激活
        printf("键盘配置切换不了（0x%08lX），直接激活文本服务\n", static_cast<unsigned long>(hr));
        hr = CoCreateInstance(kClsid, nullptr, CLSCTX_INPROC_SERVER, IID_ITfTextInputProcessorEx, reinterpret_cast<void **>(&tip));
        if (SUCCEEDED(hr))
        {
            hr = tip->ActivateEx(threadMgr, clientId, 0);
        }
        if (FAILED(hr))
        {
            printf("激活不了海峰五笔（0x%08lX）\n", static_cast<unsigned long>(hr));
            return 2;
        }
        Pump(200);
    }

    TextStore store;
    ITfDocumentMgr *docMgr = nullptr;
    ITfContext *context = nullptr;
    TfEditCookie cookie = 0;
    hr = threadMgr->CreateDocumentMgr(&docMgr);
    if (SUCCEEDED(hr))
    {
        hr = docMgr->CreateContext(clientId, 0, static_cast<ITextStoreACP *>(&store), &context, &cookie);
    }
    if (SUCCEEDED(hr))
    {
        hr = docMgr->Push(context);
    }
    if (FAILED(hr))
    {
        printf("建不起文档（0x%08lX）\n", static_cast<unsigned long>(hr));
        return 2;
    }
    HWND hwnd = CreateFrontWindow(threadMgr, docMgr);
    if (!hwnd)
    {
        return 2;
    }
    Pump(500);

    ITfKeystrokeMgr *keystrokes = nullptr;
    threadMgr->QueryInterface(IID_ITfKeystrokeMgr, reinterpret_cast<void **>(&keystrokes));
    CLSID foreground = {};
    hr = keystrokes->GetForeground(&foreground);
    if (FAILED(hr) || !IsEqualCLSID(foreground, kClsid))
    {
        printf("按键交不到海峰五笔手里（0x%08lX），打字测不了\n", static_cast<unsigned long>(hr));
        return 2;
    }

    Report(CompartmentValue(threadMgr, GUID_COMPARTMENT_KEYBOARD_OPENCLOSE) == 1, "先激活输入法、后出窗口，一开始也是中文状态");

    for (const auto &route : kRoutes)
    {
        if (Interrupted())
        {
            break;
        }
        printf("----- 软件交键的办法：%s -----\n", route.name);
        DirectTyper typer(keystrokes, &store, route.route);
        auto type = [&](const std::vector<Key> &keys)
        {
            typer.Type(std::vector<Key>{ Key{ VK_ESCAPE, false, false }, Key{ VK_LEFT, false, true } });    // 每项从头开始
            store.Replace(0, static_cast<LONG>(store.text.size()), L"");
            typer.Type(keys);
            Pump(10);
            return store.text;
        };
        RunCases(type, false, false);
        if (route.route == ROUTE_CONTRACT)
        {
            RunSettingCases(type);
        }
    }
    bool isInterrupted = Interrupted();

    if (tip)
    {
        tip->Deactivate();
        tip->Release();
    }
    keystrokes->Release();
    docMgr->Pop(TF_POPF_ALL);
    context->Release();
    docMgr->Release();
    threadMgr->Deactivate();
    threadMgr->Release();
    DestroyWindow(hwnd);
    return isInterrupted ? 2 : 0;
}

static int TestWindow()
{
    LoadLibraryW(L"msftedit.dll");
    HWND hwnd = CreateFrontWindow(nullptr, nullptr);
    if (!hwnd)
    {
        return 2;
    }
    HINSTANCE instance = GetModuleHandleW(nullptr);
    struct { const char *name; HWND hwnd; } boxes[] = {
        { "普通编辑框", CreateWindowExW(WS_EX_CLIENTEDGE, L"EDIT", L"", WS_CHILD | WS_VISIBLE | ES_AUTOHSCROLL, 10, 10, 600, 30, hwnd, nullptr, instance, nullptr) },
        { "RichEdit", CreateWindowExW(WS_EX_CLIENTEDGE, L"RICHEDIT50W", L"", WS_CHILD | WS_VISIBLE | ES_AUTOHSCROLL, 10, 60, 600, 40, hwnd, nullptr, instance, nullptr) },
    };
    HRESULT hr = ActivateHaifeng(TF_IPPMF_FORPROCESS);
    if (FAILED(hr))
    {
        printf("键盘配置切换不了（0x%08lX），打字测不了\n", static_cast<unsigned long>(hr));
        return 2;
    }
    Pump(1000);
    for (int isHalfWidth = 0; isHalfWidth < 2; isHalfWidth++)
    {
        Setting setting(L"HalfWidthPunctuation", isHalfWidth);
        for (const auto &box : boxes)
        {
            if (Interrupted())
            {
                break;
            }
            printf("----- %s%s -----\n", box.name, isHalfWidth ? "，标点设成半角" : "");
            if (!box.hwnd)
            {
                Report(false, "建不起输入框");
                continue;
            }
            SetFocus(box.hwnd);
            Pump(300);
            auto type = [&](const std::vector<Key> &keys)
            {
                SendKeys(std::vector<Key>{ Key{ VK_ESCAPE, false, false }, Key{ VK_LEFT, false, true } });     // 每项从头开始
                SetWindowTextW(box.hwnd, L"");
                SendKeys(keys);
                Pump(60);
                return WindowText(box.hwnd);
            };
            RunCases(type, true, isHalfWidth != 0);
            if (!isHalfWidth)
            {
                RunSettingCases(type);
            }
        }
    }
    bool isInterrupted = Interrupted();
    DestroyWindow(hwnd);
    return isInterrupted ? 2 : 0;
}

int wmain(int argc, wchar_t **argv)
{
    setvbuf(stdout, nullptr, _IONBF, 0);
    SetConsoleOutputCP(CP_UTF8);
    HRESULT hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    if (FAILED(hr))
    {
        printf("COM 初始化不了（0x%08lX）\n", static_cast<unsigned long>(hr));
        return 2;
    }
    int code = (argc > 1 && wcscmp(argv[1], L"window") == 0) ? TestWindow() : TestDirect();
    if (code == 2 && g_deactivated)
    {
        printf("打字中途别的窗口跑到了前面，这一趟不算\n");
    }
    if (code == 0)
    {
        printf(g_failed ? "有 %d 项失败\n" : "全部通过\n", g_failed);
        code = g_failed ? 1 : 0;
    }
    CoUninitialize();
    return code;
}
