# 临时：把打字测试改成测海峰笔画
import re
p = 'platforms/windows/tsf/test/typetest.cpp'
s = open(p, encoding='utf-8').read()
s = re.sub(r'static const CLSID kClsid = .*;', 'static const CLSID kClsid = { 0xe9ef3e59, 0x2f75, 0x4842, { 0xb5, 0xea, 0x5f, 0x05, 0xbf, 0x55, 0x44, 0x33 } };', s, count=1)
s = re.sub(r'static const GUID kProfile = .*;', 'static const GUID kProfile = { 0xb97d57c0, 0x1aa9, 0x4b9c, { 0xb8, 0x16, 0x32, 0x7c, 0xe4, 0x52, 0x2a, 0x3b } };', s, count=1)
s = s.replace('#include <windows.h>', '#define PROBE_BIHUA L"g ", L"g1", L"g2", L"gh ", L"tn ", L"tn1", L"gg{BS} ", L"g{ENTER}", L"g{ESC}", L"g{BS}", L"g{DOWN} ", L"g= ", L"g{RIGHT} ", L"{K1}{K2}{ENTER}", L"{K1} ", L"q", L"gq ",\n#include <windows.h>', 1)
open(p, 'w', encoding='utf-8').write(s)
