static long HfwbContextValue(ITfContext *pContext, REFGUID guid)
{
    long value = -1;
    ITfCompartmentMgr *mgr = nullptr;
    if (pContext && SUCCEEDED(pContext->QueryInterface(IID_ITfCompartmentMgr, (void **)&mgr)))
    {
        ITfCompartment *c = nullptr;
        if (SUCCEEDED(mgr->GetCompartment(guid, &c)))
        {
            VARIANT v;
            VariantInit(&v);
            if (c->GetValue(&v) == S_OK && v.vt == VT_I4) value = v.lVal;
            c->Release();
        }
        mgr->Release();
    }
    return value;
}

// 焦点在哪里、谁改的（调用栈上的模块，由近到远）
static void HfwbWho(ITfThreadMgr *pThreadMgr)
{
    wchar_t cls[64] = {}, fg[64] = {}, exe[MAX_PATH] = {};
    GetModuleFileNameW(nullptr, exe, MAX_PATH);
    const wchar_t *name = wcsrchr(exe, L'\\');
    HWND focus = GetFocus(), front = GetForegroundWindow();
    if (focus) GetClassNameW(focus, cls, 64);
    if (front) GetClassNameW(front, fg, 64);
    ITfDocumentMgr *doc = nullptr;
    ITfContext *top = nullptr;
    pThreadMgr->GetFocus(&doc);
    if (doc) doc->GetTop(&top);
    BOOL isThreadFocus = FALSE;
    pThreadMgr->IsThreadFocus(&isThreadFocus);
    char line[2000];
    int n = sprintf_s(line, "%llu %ls who: focus=%p %ls front=%p %ls threadfocus=%d doc=%p top=%p disabled=%ld empty=%ld |", GetTickCount64(), name ? name + 1 : exe,
        (void *)focus, cls, (void *)front, fg, isThreadFocus, (void *)doc, (void *)top,
        HfwbContextValue(top, GUID_COMPARTMENT_KEYBOARD_DISABLED), HfwbContextValue(top, GUID_COMPARTMENT_EMPTYCONTEXT));
    if (top) top->Release();
    if (doc) doc->Release();
    void *frames[60];
    USHORT count = CaptureStackBackTrace(1, 60, frames, nullptr);
    HMODULE last = nullptr;
    for (USHORT i = 0; i < count && n < 1800; i++)
    {
        HMODULE m = nullptr;
        if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, (LPCWSTR)frames[i], &m) || m == last) continue;
        last = m;
        wchar_t path[MAX_PATH] = {};
        GetModuleFileNameW(m, path, MAX_PATH);
        const wchar_t *base = wcsrchr(path, L'\\');
        n += sprintf_s(line + n, sizeof(line) - n, " %ls", base ? base + 1 : path);
    }
    n += sprintf_s(line + n, sizeof(line) - n, "\r\n");
    HANDLE h = CreateFileW(L"C:\\hfwb-trace\\compartments.log", FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    DWORD written = 0;
    WriteFile(h, line, n, &written, nullptr);
    CloseHandle(h);
}

