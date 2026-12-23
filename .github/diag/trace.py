# 临时：给输入法加上按键记录（只在测试机上编译，不进仓库的正式源码）
import sys
p = sys.argv[1] + '/platforms/windows/tsf/KeyEventSink.cpp'
s = open(p, encoding='utf-8').read()
s = s.replace('// 0xF003, 0xF004 are the keys', r'''#include <stdio.h>
static void HfwbTrace(const char *what, WPARAM vk, LPARAM lParam, WCHAR wch, BOOL eaten, BOOL composing)
{
    static HANDLE h = INVALID_HANDLE_VALUE;
    if (h == INVALID_HANDLE_VALUE)
    {
        wchar_t exe[MAX_PATH] = {}, path[MAX_PATH] = {};
        GetModuleFileNameW(nullptr, exe, MAX_PATH);
        const wchar_t *name = wcsrchr(exe, L'\\');
        swprintf_s(path, L"C:\\hfwb-trace\\%s-%lu.log", name ? name + 1 : exe, GetCurrentProcessId());
        h = CreateFileW(path, FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    }
    wchar_t cls[64] = {};
    HWND focus = GetFocus();
    if (focus) GetClassNameW(focus, cls, 64);
    char line[400];
    int n = sprintf_s(line, "%llu t%lu %s vk=%02X l=%08lX wch=%04X eaten=%d composing=%d focus=%p %ls\r\n", GetTickCount64(), GetCurrentThreadId(),
        what, (unsigned)vk, (unsigned long)lParam, (unsigned)wch, eaten, composing, (void *)focus, cls);
    DWORD written = 0;
    if (n > 0) WriteFile(h, line, n, &written, nullptr);
}

// 0xF003, 0xF004 are the keys''', 1)
def after(s, anchor, func, what):
    i = s.index('STDAPI CSampleIME::' + func + '(')
    j = s.index(anchor, i)
    k = s.index('\n', j) + 1
    return s[:k] + '    HfwbTrace("%s", wParam, lParam, wch, *pIsEaten, _IsComposing());\n' % what + s[k:]
for func, what in (('OnTestKeyDown', 'ask-down'), ('OnKeyDown', 'key-down'), ('OnTestKeyUp', 'ask-up'), ('OnKeyUp', 'key-up')):
    s = after(s, '*pIsEaten = _IsKeyEaten(', func, what)
open(p, 'w', encoding='utf-8').write(s)
print('已加按键记录', p)
