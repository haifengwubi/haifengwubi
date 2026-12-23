// hfwb-typetest：把按键交给海峰五笔，核对最后上屏的字（CI 用，不随安装包发布）。先装好海峰五笔。
//
//   hfwb-typetest               经 TSF 直接交键。软件交键的办法有好几种，逐种打一遍
//   hfwb-typetest window        开一个窗口，真的按键，打进普通编辑框和 RichEdit
//   hfwb-typetest session       把本次登录里所有程序的输入法换成海峰五笔（给别的程序做实测用）
//   hfwb-typetest send 按键      把按键送给当前的前台窗口
//
// 软件交键的办法：按微软的规定，软件先问输入法收不收（TestKeyDown），说收才正式交来（KeyDown）；
// 说不收，这个键就归软件自己处理，不再交来。实际上也有不管收不收都交的，有连问几声的，有不问就交的。
// 不论哪种，打出来的字都应该一样。
//
// 按键的写法：直接写字符，{K0} 至 {K9} 是小键盘的数字，{K.} {K/} {K*} {K-} {K+} 是小键盘的符号，
// 另有 {BS} {ENTER} {TAB} {ESC} {LEFT} {RIGHT} {UP} {DOWN} {HOME} {END} {F2} {SHIFT}（单按一下）、{^S} 这样的 Ctrl 组合键、{WAIT}（停半秒）。
//
// 全部通过返回 0，有不对的返回 1；这台机器上测不了（取不到前台窗口等）返回 2。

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
static bool g_probe = false;    // 只把打出来的字列出来看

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
// 按键
//

struct Key
{
    UINT vk;        // 0 表示停半秒
    bool shift;
    bool ctrl;
    bool extended;
};

static bool ParseKeys(const wchar_t *text, std::vector<Key> *keys)
{
    static const struct { const wchar_t *name; UINT vk; bool extended; } kNamed[] = {
        { L"K.", VK_DECIMAL, false }, { L"K/", VK_DIVIDE, true }, { L"K*", VK_MULTIPLY, false },
        { L"K-", VK_SUBTRACT, false }, { L"K+", VK_ADD, false },
        { L"BS", VK_BACK, false }, { L"ENTER", VK_RETURN, false }, { L"TAB", VK_TAB, false }, { L"ESC", VK_ESCAPE, false },
        { L"LEFT", VK_LEFT, true }, { L"RIGHT", VK_RIGHT, true }, { L"UP", VK_UP, true }, { L"DOWN", VK_DOWN, true },
        { L"HOME", VK_HOME, true }, { L"END", VK_END, true }, { L"F2", VK_F2, false },
    };
    static const struct { wchar_t ch; UINT vk; bool shift; } kSymbols[] = {
        { L'.', VK_OEM_PERIOD, false }, { L',', VK_OEM_COMMA, false }, { L':', VK_OEM_1, true }, { L';', VK_OEM_1, false },
        { L' ', VK_SPACE, false }, { L'/', VK_OEM_2, false }, { L'-', VK_OEM_MINUS, false }, { L'=', VK_OEM_PLUS, false },
        { L'?', VK_OEM_2, true }, { L'!', '1', true }, { L'%', '5', true }, { L'(', '9', true }, { L')', '0', true },
        { L'[', VK_OEM_4, false }, { L']', VK_OEM_6, false }, { L'\\', VK_OEM_5, false }, { L'^', '6', true }, { L'_', VK_OEM_MINUS, true },
        { L'`', VK_OEM_3, false }, { L'~', VK_OEM_3, true }, { L'$', '4', true }, { L'"', VK_OEM_7, true }, { L'\'', VK_OEM_7, false },
        { L'<', VK_OEM_COMMA, true }, { L'>', VK_OEM_PERIOD, true }, { L'+', VK_OEM_PLUS, true }, { L'*', '8', true }, { L'@', '2', true },
        { L'#', '3', true }, { L'&', '7', true }, { L'|', VK_OEM_5, true },
    };
    for (const wchar_t *p = text; *p; p++)
    {
        if (*p == L'{')
        {
            const wchar_t *close = wcschr(p, L'}');
            if (!close)
            {
                return false;
            }
            std::wstring name(p + 1, close);
            p = close;
            if (name == L"LB" || name == L"RB")
            {
                keys->push_back(Key{ static_cast<UINT>(name == L"LB" ? VK_OEM_4 : VK_OEM_6), true, false, false });
                continue;
            }
            if (name == L"SHIFT+SPACE")
            {
                keys->push_back(Key{ VK_SPACE, true, false, false });
                continue;
            }
            if (name == L"SHIFT")
            {
                keys->push_back(Key{ VK_SHIFT, false, false, false });
                continue;
            }
            if (name == L"WAIT")
            {
                keys->push_back(Key{ 0, false, false, false });
                continue;
            }
            if (name.size() == 2 && name[0] == L'K' && name[1] >= L'0' && name[1] <= L'9')
            {
                keys->push_back(Key{ static_cast<UINT>(VK_NUMPAD0 + (name[1] - L'0')), false, false, false });
                continue;
            }
            if (name.size() == 2 && name[0] == L'^')
            {
                keys->push_back(Key{ static_cast<UINT>(name[1]), false, true, false });
                continue;
            }
            bool found = false;
            for (const auto &k : kNamed)
            {
                if (name == k.name)
                {
                    keys->push_back(Key{ k.vk, false, false, k.extended });
                    found = true;
                }
            }
            if (!found)
            {
                return false;
            }
            continue;
        }
        if (*p >= L'0' && *p <= L'9')
        {
            keys->push_back(Key{ static_cast<UINT>(*p), false, false, false });
            continue;
        }
        if (*p >= L'a' && *p <= L'z')
        {
            keys->push_back(Key{ static_cast<UINT>(*p - L'a' + L'A'), false, false, false });
            continue;
        }
        if (*p >= L'A' && *p <= L'Z')
        {
            keys->push_back(Key{ static_cast<UINT>(*p), true, false, false });
            continue;
        }
        bool found = false;
        for (const auto &s : kSymbols)
        {
            if (*p == s.ch)
            {
                keys->push_back(Key{ s.vk, s.shift, false, false });
                found = true;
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
    { L"19.6",                                         L"19.6",      "数字后的句点出小数点" },
    { L"{K1}{K9}{K.}{K6}",                             L"19.6",      "小键盘的数字、小数点" },
    { L"{K.}{K5}",                                     L".5",        "小键盘的小数点打头" },
    { L"19{K.}6",                                      L"19.6",      "主键盘的数字，小键盘的小数点" },
    { L"{K1}{K9}.{K6}",                                L"19.6",      "小键盘的数字，主键盘的句点" },
    { L"1,234.50",                                     L"1,234.50",  "数字后的逗号、句点保持英文" },
    { L"12:30",                                        L"12:30",     "数字后的冒号保持英文" },
    { L"3..",                                          L"3.\x3002",  "小数点后面再打句点，出句号" },
    { L"g .",                                          L"\x4E00\x3002", "汉字后的句点出句号" },
    { L"g1.",                                          L"\x4E00\x3002", "数字用来选字时，后面的句点出句号" },
    { L"5{BS}.",                                       L"\x3002",    "数字删掉以后，句点出句号" },
    { L"g 3.5",                                        L"\x4E00" L"3.5", "汉字后面打小数" },
    { L"{K1}{K/}{K2}{K*}{K3}{K-}{K4}{K+}{K5}",         L"1/2*3-4+5", "小键盘的加减乘除" },
    { L"g{K.}",                                        L"\x4E00.",   "打着码按小键盘的小数点，先上屏首选" },
};

static const wchar_t *const kProbe[] = {
#ifdef PROBE_BIHUA
    PROBE_BIHUA
#else
    L"g ", L"ylyi", L"lfwo", L"khlgg ", L"qxxu ", L"gg2", L"gg3", L"g{ENTER}", L"g{ESC}", L"gg{BS} ", L"g{BS}", L"gggg= ", L"gggg{DOWN} ", L"gg{RIGHT} ",
#endif
    L",", L".", L"?", L"!", L";", L":", L"()", L"[]", L"\\", L"^", L"_", L"`", L"{LB}{RB}", L"~", L"$", L"\"\"", L"''", L"<<>>",
    L"g,", L"g?", L"g:", L"g(", L"g^", L"g/", L"g+", L"g*", L"g@", L"g#", L"g%", L"g&", L"g|", L"g- ",
    L"/", L"+", L"*", L"@", L"#", L"%", L"&", L"|", L"-", L"=",
    L"{SHIFT}abc,.{SHIFT}g ", L"G", L"gG", L"3g ", L"g 5", L"g{SHIFT}{SHIFT}", L"{SHIFT+SPACE}12,.{SHIFT+SPACE}3", L"gz ", L"g{K5}", L"g{LEFT} ",
    L"{SHIFT}19.6{SHIFT}", L"{SHIFT}5{SHIFT}.",
};

//
// 自己处理文字的软件（ITextStoreACP），文字都在内存里
//

class TextStore : public ITextStoreACP, public ITfContextOwnerCompositionSink
{
public:
    explicit TextStore(HWND hwnd) : _hwnd(hwnd) {}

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
    STDMETHODIMP GetWnd(TsViewCookie, HWND *hwnd) override { *hwnd = _hwnd; return S_OK; }

private:
    HWND _hwnd;
    ITextStoreACPSink *_sink = nullptr;
    DWORD _lock = 0;
    bool _upgrade = false;
};

enum Route
{
    ROUTE_CONTRACT,        // 先问，说不收就不再交
    ROUTE_ALWAYS,          // 问过以后，收不收都交
    ROUTE_ASK_TWICE,       // 连问两声，说不收就不再交
    ROUTE_ASK_TWICE_ALWAYS,
    ROUTE_NO_ASK,          // 不问就交
};

static const struct { Route route; const char *name; } kRoutes[] = {
    { ROUTE_CONTRACT, "先问，说不收就不再交" },
    { ROUTE_ALWAYS, "问过以后，收不收都交" },
    { ROUTE_ASK_TWICE, "连问两声，说不收就不再交" },
    { ROUTE_ASK_TWICE_ALWAYS, "连问两声，收不收都交" },
    { ROUTE_NO_ASK, "不问就交" },
};

class DirectTyper
{
public:
    DirectTyper(ITfKeystrokeMgr *mgr, TextStore *store, Route route) : _mgr(mgr), _store(store), _route(route) {}

    void Type(const std::vector<Key> &keys)
    {
        for (const Key &key : keys)
        {
            if (key.vk == 0)
            {
                Pump(500);
                continue;
            }
            if (key.shift)
            {
                Stroke(Key{ VK_SHIFT, false, false, false }, true);
            }
            Stroke(key, true);
            Stroke(key, false);
            if (key.shift)
            {
                Stroke(Key{ VK_SHIFT, false, false, false }, false);
            }
            Pump(2);
        }
    }

private:
    static void SetKeyState(UINT vk, bool down)
    {
        BYTE state[256] = {};
        GetKeyboardState(state);
        state[vk] = down ? 0x80 : 0;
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

static void SendKeys(const std::vector<Key> &keys, void (*wait)(DWORD))
{
    for (const Key &key : keys)
    {
        if (key.vk == 0)
        {
            wait(500);
            continue;
        }
        if (key.ctrl) SendStroke(VK_CONTROL, false, true);
        if (key.shift) SendStroke(VK_SHIFT, false, true);
        SendStroke(key.vk, key.extended, true);
        wait(20);
        SendStroke(key.vk, key.extended, false);
        if (key.shift) SendStroke(VK_SHIFT, false, false);
        if (key.ctrl) SendStroke(VK_CONTROL, false, false);
        wait(40);
    }
}

static void JustSleep(DWORD ms)
{
    Sleep(ms);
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

static void ShowState(ITfThreadMgr *threadMgr, const char *when)
{
    ITfDocumentMgr *docMgr = nullptr;
    ITfContext *context = nullptr;
    HRESULT hrFocus = threadMgr->GetFocus(&docMgr);
    if (docMgr)
    {
        docMgr->GetTop(&context);
    }
    printf("  %s：中文开着 %ld，键盘停用 %ld/%ld，空窗口 %ld/%ld，焦点文档 %s（0x%08lX），上下文 %s\n", when,
           CompartmentValue(threadMgr, GUID_COMPARTMENT_KEYBOARD_OPENCLOSE),
           CompartmentValue(threadMgr, GUID_COMPARTMENT_KEYBOARD_DISABLED), CompartmentValue(context, GUID_COMPARTMENT_KEYBOARD_DISABLED),
           CompartmentValue(threadMgr, GUID_COMPARTMENT_EMPTYCONTEXT), CompartmentValue(context, GUID_COMPARTMENT_EMPTYCONTEXT),
           docMgr ? "有" : "无", static_cast<unsigned long>(hrFocus), context ? "有" : "无");
    if (context) context->Release();
    if (docMgr) docMgr->Release();
}

static void OpenChinese(ITfThreadMgr *threadMgr, TfClientId clientId)
{
    ITfCompartmentMgr *mgr = nullptr;
    if (SUCCEEDED(threadMgr->QueryInterface(IID_ITfCompartmentMgr, reinterpret_cast<void **>(&mgr))))
    {
        ITfCompartment *compartment = nullptr;
        if (SUCCEEDED(mgr->GetCompartment(GUID_COMPARTMENT_KEYBOARD_OPENCLOSE, &compartment)))
        {
            VARIANT var;
            VariantInit(&var);
            var.vt = VT_I4;
            var.lVal = 1;
            HRESULT hr = compartment->SetValue(clientId, &var);
            printf("  切到中文：0x%08lX\n", static_cast<unsigned long>(hr));
            compartment->Release();
        }
        mgr->Release();
    }
}

static HWND CreateFrontWindow()
{
    WNDCLASSW wc = {};
    wc.lpfnWndProc = DefWindowProcW;
    wc.hInstance = GetModuleHandleW(nullptr);
    wc.lpszClassName = L"hfwb-typetest";
    wc.hbrBackground = reinterpret_cast<HBRUSH>(COLOR_WINDOW + 1);
    RegisterClassW(&wc);
    HWND hwnd = CreateWindowExW(0, wc.lpszClassName, L"hfwb-typetest", WS_OVERLAPPEDWINDOW, 100, 100, 640, 360, nullptr, nullptr, wc.hInstance, nullptr);
    ShowWindow(hwnd, SW_SHOWNORMAL);
    for (int i = 0; i < 20 && GetForegroundWindow() != hwnd; i++)
    {
        // 系统不让后台程序抢前台；先按一下 Alt，就让了
        SendStroke(VK_MENU, false, true);
        SendStroke(VK_MENU, false, false);
        SetForegroundWindow(hwnd);
        Pump(100);
    }
    if (GetForegroundWindow() == hwnd)
    {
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
    HWND hwnd = CreateFrontWindow();
    if (!hwnd)
    {
        return 2;
    }
    SetFocus(hwnd);
    ITfThreadMgrEx *threadMgr = nullptr;
    HRESULT hr = CoCreateInstance(CLSID_TF_ThreadMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfThreadMgrEx, reinterpret_cast<void **>(&threadMgr));
    TfClientId clientId = TF_CLIENTID_NULL;
    if (FAILED(hr) || FAILED(threadMgr->ActivateEx(&clientId, 0)))
    {
        printf("取不到 TSF 线程管理器（0x%08lX）\n", static_cast<unsigned long>(hr));
        return 2;
    }

    TextStore store(hwnd);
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
    if (SUCCEEDED(hr))
    {
        ITfDocumentMgr *previous = nullptr;
        threadMgr->AssociateFocus(hwnd, docMgr, &previous);
        if (previous)
        {
            previous->Release();
        }
        hr = threadMgr->SetFocus(docMgr);
    }
    if (FAILED(hr))
    {
        printf("建不起文字窗口（0x%08lX）\n", static_cast<unsigned long>(hr));
        return 2;
    }

    // Windows Server 上键盘配置管理不可用，就自己建一个文本服务对象来激活
    ITfTextInputProcessorEx *tip = nullptr;
    hr = ActivateHaifeng(TF_IPPMF_FORPROCESS);
    Pump(500);
    if (FAILED(hr) || !HaifengActive(threadMgr))
    {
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

    ITfKeystrokeMgr *keystrokes = nullptr;
    threadMgr->QueryInterface(IID_ITfKeystrokeMgr, reinterpret_cast<void **>(&keystrokes));
    CLSID foreground = {};
    hr = keystrokes->GetForeground(&foreground);
    printf("前台文本服务：%s（0x%08lX）\n", IsEqualCLSID(foreground, kClsid) ? "海峰五笔" : "不是海峰五笔", static_cast<unsigned long>(hr));

    ShowState(threadMgr, "激活以后");
    OpenChinese(threadMgr, clientId);
    ShowState(threadMgr, "切换以后");
    {
        BOOL eaten = FALSE;
        hr = keystrokes->TestKeyDown('G', KeyLParam(Key{ 'G', false, false, false }, true), &eaten);
        printf("  问 g 收不收：%d（0x%08lX）\n", eaten, static_cast<unsigned long>(hr));
    }

    for (const auto &route : kRoutes)
    {
        if (g_probe && route.route != ROUTE_CONTRACT && route.route != ROUTE_NO_ASK)
        {
            continue;
        }
        printf("----- 软件交键的办法：%s -----\n", route.name);
        for (const wchar_t *probe : kProbe)
        {
            if (!g_probe)
            {
                break;
            }
            std::vector<Key> keys;
            if (!ParseKeys(probe, &keys))
            {
                printf("看不懂 %s\n", Utf8(probe).c_str());
                continue;
            }
            store.Replace(0, static_cast<LONG>(store.text.size()), L"");
            DirectTyper typer(keystrokes, &store, route.route);
            typer.Type(std::vector<Key>{ Key{ VK_LEFT, false, false, true } });
            typer.Type(keys);
            Pump(20);
            std::wstring got = store.text;
            typer.Type(std::vector<Key>{ Key{ VK_ESCAPE, false, false, false } });
            Pump(5);
            printf("  %-28s 出“%s”%s\n", Utf8(probe).c_str(), Utf8(got).c_str(), CompartmentValue(threadMgr, GUID_COMPARTMENT_KEYBOARD_OPENCLOSE) == 1 ? "" : "  （成了英文状态）");
        }
        if (g_probe)
        {
            continue;
        }
        for (const Case &c : kCases)
        {
            std::vector<Key> keys;
            if (!ParseKeys(c.keys, &keys))
            {
                Report(false, std::string("看不懂的按键：") + Utf8(c.keys));
                continue;
            }
            store.Replace(0, static_cast<LONG>(store.text.size()), L"");
            DirectTyper typer(keystrokes, &store, route.route);
            typer.Type(std::vector<Key>{ Key{ VK_LEFT, false, false, true } });   // 每项从头开始
            typer.Type(keys);
            Pump(20);
            Report(store.text == c.expect, std::string(c.what) + "：" + Utf8(c.keys) + " 出“" + Utf8(store.text) + "”"
                + (store.text == c.expect ? "" : "，应该是“" + Utf8(c.expect) + "”"));
        }
    }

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
    return 0;
}

static int TestWindow()
{
    LoadLibraryW(L"msftedit.dll");
    HWND hwnd = CreateFrontWindow();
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
        printf("键盘配置切换不了（0x%08lX），真的按键测不了\n", static_cast<unsigned long>(hr));
        return 2;
    }
    Pump(1000);
    ITfThreadMgr *threadMgr = nullptr;
    CoCreateInstance(CLSID_TF_ThreadMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfThreadMgr, reinterpret_cast<void **>(&threadMgr));
    TfClientId clientId = TF_CLIENTID_NULL;
    threadMgr->Activate(&clientId);
    for (const auto &box : boxes)
    {
        printf("----- %s -----\n", box.name);
        if (!box.hwnd)
        {
            Report(false, "建不起输入框");
            continue;
        }
        SetFocus(box.hwnd);
        Pump(500);
        ShowState(threadMgr, "得到焦点以后");
        OpenChinese(threadMgr, clientId);
        Pump(100);
        ShowState(threadMgr, "切换以后");
        for (const wchar_t *probe : kProbe)
        {
            if (!g_probe)
            {
                break;
            }
            std::vector<Key> keys;
            ParseKeys(probe, &keys);
            SetWindowTextW(box.hwnd, L"");
            SendKeys(std::vector<Key>{ Key{ VK_LEFT, false, false, true } }, Pump);
            SendKeys(keys, Pump);
            Pump(120);
            std::wstring got = WindowText(box.hwnd);
            SendKeys(std::vector<Key>{ Key{ VK_ESCAPE, false, false, false } }, Pump);
            printf("  %-28s 出“%s”%s\n", Utf8(probe).c_str(), Utf8(got).c_str(), CompartmentValue(threadMgr, GUID_COMPARTMENT_KEYBOARD_OPENCLOSE) == 1 ? "" : "  （成了英文状态）");
        }
        if (g_probe)
        {
            continue;
        }
        for (const Case &c : kCases)
        {
            std::vector<Key> keys;
            ParseKeys(c.keys, &keys);
            SetWindowTextW(box.hwnd, L"");
            SendKeys(std::vector<Key>{ Key{ VK_LEFT, false, false, true } }, Pump);
            SendKeys(keys, Pump);
            Pump(150);
            std::wstring got = WindowText(box.hwnd);
            Report(got == c.expect, std::string(c.what) + "：" + Utf8(c.keys) + " 出“" + Utf8(got) + "”"
                + (got == c.expect ? "" : "，应该是“" + Utf8(c.expect) + "”"));
        }
    }
    DestroyWindow(hwnd);
    return 0;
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
    std::wstring mode = argc > 1 ? argv[1] : L"";
    int code = 0;
    if (mode == L"session")
    {
        hr = ActivateHaifeng(TF_IPPMF_FORSESSION);
        printf("本次登录里的输入法换成海峰五笔：0x%08lX\n", static_cast<unsigned long>(hr));
        Pump(500);
        code = SUCCEEDED(hr) ? 0 : 2;
    }
    else if (mode == L"send" && argc > 2)
    {
        std::vector<Key> keys;
        if (!ParseKeys(argv[2], &keys))
        {
            printf("看不懂的按键\n");
            code = 1;
        }
        else
        {
            SendKeys(keys, JustSleep);
        }
    }
    else
    {
        g_probe = argc > 2 && std::wstring(argv[2]) == L"probe";
        code = mode == L"window" ? TestWindow() : TestDirect();
        if (code == 0)
        {
            printf(g_failed ? "有 %d 项失败\n" : "全部通过\n", g_failed);
            code = g_failed ? 1 : 0;
        }
    }
    CoUninitialize();
    return code;
}
