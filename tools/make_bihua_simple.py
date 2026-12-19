#!/usr/bin/env python3
"""由全汉字笔画码表生成简化版：6、7、8、9、0 依次换成 1、2、3、4、5，
不区分交叉；同一字因此重复的码合并，只留第一次出现的。

用法：python3 tools/make_bihua_simple.py [全表] [简化版]
"""
import sys

src = sys.argv[1] if len(sys.argv) > 1 else 'bihua/全汉字笔画码表.txt'
dst = sys.argv[2] if len(sys.argv) > 2 else 'bihua/全汉字笔画码表_简化版.txt'
tr = str.maketrans('67890', '12345')
out = []
for line in open(src, encoding='utf-8'):
    cp, ch, main, alts = line.rstrip('\n').split('\t')
    codes = []
    for c in [main] + [a for a in alts.split(',') if a]:
        c = c.translate(tr)
        if c not in codes:
            codes.append(c)
    out.append('\t'.join([cp, ch, codes[0], ','.join(codes[1:])]))
with open(dst, 'w', encoding='utf-8', newline='\n') as f:
    f.write('\n'.join(out) + '\n')
