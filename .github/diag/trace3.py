# 临时：记下中英文状态是谁改的（只在测试机上编译）
import re, sys
root = sys.argv[1] + '/platforms/windows/tsf/'
helper = r'''
#include <stdio.h>
static void HfwbNote(const char *what, REFGUID guid, long value)
{
    HANDLE h = CreateFileW(L"C:\\hfwb-trace\\compartments.log", FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    const char *name = IsEqualGUID(guid, GUID_COMPARTMENT_KEYBOARD_OPENCLOSE) ? "OPENCLOSE" : IsEqualGUID(guid, GUID_COMPARTMENT_KEYBOARD_INPUTMODE_CONVERSION) ? "CONVERSION" : "other";
    char line[600];
    wchar_t exe[MAX_PATH] = {}; GetModuleFileNameW(nullptr, exe, MAX_PATH); const wchar_t *base = wcsrchr(exe, L'\\');
    int n = sprintf_s(line, "%llu %ls p%lu t%lu %s %s=%ld\r\n", GetTickCount64(), base ? base + 1 : exe, GetCurrentProcessId(), GetCurrentThreadId(), what, name, value);
    DWORD written = 0;
    if (n > 0) WriteFile(h, line, n, &written, nullptr);
    CloseHandle(h);
}
'''
p = root + 'Compartment.cpp'
s = open(p, encoding='utf-8').read()
s = s.replace('#include "Globals.h"\n', '#include "Globals.h"\n' + helper, 1)
s = s.replace('        var.lVal = flag;\n', '        var.lVal = flag;\n        HfwbNote("we set", _guidCompartment, flag);\n', 1)
s = s.replace('        var.lVal = dw;\n', '        var.lVal = dw;\n        HfwbNote("we set", _guidCompartment, (long)dw);\n', 1)
open(p, 'w', encoding='utf-8').write(s)
import os
who = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'who.inc'), encoding='utf-8').read()
p = root + 'CompositionProcessorEngine.cpp'
s = open(p, encoding='utf-8').read()
i = s.index('//////////'); s = s[:i] + helper + who + s[i:]
s = s.replace('''    if (IsEqualGUID(guidCompartment, Global::SampleIMEGuidCompartmentDoubleSingleByte) ||
''', '''    {
        DWORD now = 0;
        CCompartment c(pThreadMgr, fakeThis->_tfClientId, guidCompartment);
        c._GetCompartmentDWORD(now);
        HfwbNote("changed", guidCompartment, (long)now);
        if (IsEqualGUID(guidCompartment, GUID_COMPARTMENT_KEYBOARD_INPUTMODE_CONVERSION) || IsEqualGUID(guidCompartment, GUID_COMPARTMENT_KEYBOARD_OPENCLOSE)) HfwbWho(pThreadMgr);
    }
    if (IsEqualGUID(guidCompartment, Global::SampleIMEGuidCompartmentDoubleSingleByte) ||
''', 1)
s = s.replace('''    SetupPreserved(pThreadMgr, tfClientId);''', '''    {
        DWORD a = 0, b = 0;
        CCompartment c1(pThreadMgr, tfClientId, GUID_COMPARTMENT_KEYBOARD_OPENCLOSE), c2(pThreadMgr, tfClientId, GUID_COMPARTMENT_KEYBOARD_INPUTMODE_CONVERSION);
        c1._GetCompartmentDWORD(a); c2._GetCompartmentDWORD(b);
        HfwbNote("activating, before", GUID_COMPARTMENT_KEYBOARD_OPENCLOSE, (long)a); HfwbNote("activating, before", GUID_COMPARTMENT_KEYBOARD_INPUTMODE_CONVERSION, (long)b);
    }
    SetupPreserved(pThreadMgr, tfClientId);''', 1)
s = s.replace('''    SetupDictionaryFile();

Exit:''', '''    SetupDictionaryFile();
    HfwbNote("activated", GUID_NULL, 0);

Exit:''', 1)
open(p, 'w', encoding='utf-8').write(s)

p = root + 'ActiveLanguageProfileNotifySink.cpp'
s = open(p, encoding='utf-8').read()
i = s.index('//+-----'); s = s[:i] + helper + s[i:]
s = s.replace('        _pCompositionProcessorEngine->PublishInputMode(_pThreadMgr);', '        HfwbNote("OnActivated", GUID_NULL, 0);\n        _pCompositionProcessorEngine->PublishInputMode(_pThreadMgr);')
open(p, 'w', encoding='utf-8').write(s)
p = root + 'SampleIME.cpp'
s = open(p, encoding='utf-8').read()
i = s.index('//+-----'); s = s[:i] + helper + s[i:]
s = s.replace('    _pThreadMgr = pThreadMgr;\n', '    HfwbNote("ActivateEx, flags", GUID_NULL, (long)dwFlags);\n    _pThreadMgr = pThreadMgr;\n', 1)
s = s.replace('STDAPI CSampleIME::Deactivate()\n{\n', 'STDAPI CSampleIME::Deactivate()\n{\n    HfwbNote("Deactivate", GUID_NULL, 0);\n', 1)
open(p, 'w', encoding='utf-8').write(s)
p = root + 'KeyEventSink.cpp'
s = open(p, encoding='utf-8').read()
i = s.index('// 0xF003, 0xF004 are the keys'); s = s[:i] + helper + s[i:]
s = s.replace('    _digitMemory.KeyDown(wParam, lParam, FALSE);\n', """    _digitMemory.KeyDown(wParam, lParam, FALSE);
    {
        DWORD a = 9, b = 9;
        CCompartment c1(_pThreadMgr, _tfClientId, GUID_COMPARTMENT_KEYBOARD_OPENCLOSE), c2(_pThreadMgr, _tfClientId, GUID_COMPARTMENT_KEYBOARD_INPUTMODE_CONVERSION);
        c1._GetCompartmentDWORD(a); c2._GetCompartmentDWORD(b);
        static DWORD la = 99, lb = 99;
        if (a != la) HfwbNote("key", GUID_COMPARTMENT_KEYBOARD_OPENCLOSE, (long)a);
        if (b != lb) HfwbNote("key", GUID_COMPARTMENT_KEYBOARD_INPUTMODE_CONVERSION, (long)b);
        la = a; lb = b;
    }
""", 1)
open(p, 'w', encoding='utf-8').write(s)
print('已加状态记录')
