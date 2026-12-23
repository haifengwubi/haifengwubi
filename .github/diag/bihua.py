# 临时：把打字测试改成测海峰笔画（小键盘的数字在海峰笔画里是笔画，不测）
import re
p = 'platforms/windows/tsf/test/typetest.cpp'
s = open(p, encoding='utf-8').read()
s = re.sub(r'static const CLSID kClsid = .*;', 'static const CLSID kClsid = { 0xe9ef3e59, 0x2f75, 0x4842, { 0xb5, 0xea, 0x5f, 0x05, 0xbf, 0x55, 0x44, 0x33 } };', s, count=1)
s = re.sub(r'static const GUID kProfile = .*;', 'static const GUID kProfile = { 0xb97d57c0, 0x1aa9, 0x4b9c, { 0xb8, 0x16, 0x32, 0x7c, 0xe4, 0x52, 0x2a, 0x3b } };', s, count=1)
lines = [l for l in s.split('\n') if not re.search(r'^\s*\{ L".*\{K\d\}', l)]
open(p, 'w', encoding='utf-8').write('\n'.join(lines))
