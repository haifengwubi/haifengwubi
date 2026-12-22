#!/usr/bin/env python3
"""生成两平台输入法共用的附加数据，写到 tables/extras/：

  tghz2013.txt  《通用规范汉字表》（2013）8105 字，取自 Unihan 的 kTGHZ2013 字段
  gbk.txt       GBK 能编码的汉字（按 Python 的 gbk 编解码器判断）
  assoc.txt     联想词语用的词表：码表里两字以上的词（不含 ⫝̸ 这样的符号词组），按实测词频从高到低排列；中词库才有的词后面标“<Tab>2”，
                大词库才有的标“<Tab>3”，小词库里的不标

这三个文件随源码保存，构建时直接使用；只有更新 Unicode 版本、词频或码表词语时才需要重跑本脚本。
“字符集过滤”只管汉字（中日韩统一表意文字及其扩展区、兼容表意文字），其余字符一律放行。

用法：
  python3 tools/make_extras.py --unihan Unihan解压目录 --counts 词频.json
词频文件是对知乎语料（2011–2023，按年份均衡抽取的 7,804 万字）切词后统计的词次，格式 {"cnt": [{词: 次数}, …]}；
切词词典是 jieba 自带的词典加码表里的词，九个字以上的词切词时不收，按字串数。怎么数的见 SOURCES.md。
"""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'tables' / 'extras'


def is_han(cp):
    return (0x3400 <= cp <= 0x4DBF or 0x4E00 <= cp <= 0x9FFF or 0xF900 <= cp <= 0xFAFF
            or 0x20000 <= cp <= 0x3FFFF)


def table_chars_and_words():
    """返回 (码表用字, {词: 码表里的先后}, {词: 档})。档：1 小词库里有，2 中词库才有，3 大词库才有。"""
    chars, words, order = set(), {}, 0
    level = {}
    for lv, tier in ((1, 'small'), (2, 'medium'), (3, 'large')):
        for v in ('86', '98'):
            for line in (ROOT / 'tables' / ('haifengwubi%s-%s.txt' % (v, tier))).read_text(encoding='utf-8').splitlines():
                if not line or line.startswith('#') or '\t' not in line:
                    continue
                word = line.split('\t', 1)[1]
                chars.update(word)
                if len(word) >= 2 and any(is_han(ord(ch)) for ch in word):   # 符号词组（如 ⫝̸）不进联想词表
                    level.setdefault(word, lv)
                    if word not in words:
                        words[word] = order
                        order += 1
    return chars, words, level


def write(path, header, lines):
    text = ''.join('# %s\n' % h for h in header) + ''.join('%s\n' % s for s in lines)
    path.write_text(text, encoding='utf-8')
    print('%s：%d 行' % (path.relative_to(ROOT), len(lines)))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--unihan', required=True, type=Path)
    ap.add_argument('--counts', required=True, type=Path)
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)

    tghz = []
    for line in (a.unihan / 'Unihan_Readings.txt').read_text(encoding='utf-8').splitlines():
        parts = line.split('\t')
        if len(parts) == 3 and parts[1] == 'kTGHZ2013':
            tghz.append(int(parts[0][2:], 16))
    tghz.sort()
    if len(tghz) != 8105:
        raise SystemExit('kTGHZ2013 应有 8105 字，实得 %d' % len(tghz))

    chars, words, level = table_chars_and_words()
    han = sorted(ord(c) for c in chars if is_han(ord(c)))
    gbk = []
    for cp in han:
        try:
            chr(cp).encode('gbk')
            gbk.append(cp)
        except UnicodeEncodeError:
            pass
    missing = [cp for cp in tghz if chr(cp) not in chars]
    if missing:
        print('注意：通用规范汉字表有 %d 字不在码表里：%s' % (len(missing), ''.join(map(chr, missing[:20]))))

    data = json.loads(a.counts.read_text(encoding='utf-8'))
    freq = {}
    for part in data['cnt']:
        for w, n in part.items():
            freq[w] = freq.get(w, 0) + n
    ranked = sorted(words, key=lambda w: (-freq.get(w, 0), words[w]))
    counted = sum(1 for w in words if freq.get(w, 0) > 0)

    write(OUT / 'tghz2013.txt', [
        '《通用规范汉字表》（2013）8105 字，每行一字，按码位排列。',
        '来源：Unicode 18.0 Unihan 数据库 kTGHZ2013 字段（Unicode 许可）。由 tools/make_extras.py 生成。',
    ], [chr(cp) for cp in tghz])
    write(OUT / 'gbk.txt', [
        '码表中 GBK 能编码的汉字，每行一字，按码位排列。由 tools/make_extras.py 生成。',
    ], [chr(cp) for cp in gbk])
    write(OUT / 'assoc.txt', [
        '联想词语词表：码表里两字以上的词，按词频从高到低排列，每行一词；中词库才有的词后面标“<Tab>2”，大词库才有的标“<Tab>3”，',
        '小词库里的不标。输入法只列所选词库档位以内的词；选无词库时按中词库列。',
        '词频为知乎语料（2011–2023，按年份均衡抽取的 7,804 万字）切词统计的词次；语料里没出现的词（%d 个）按码表顺序排在后面。' % (len(words) - counted),
        '由 tools/make_extras.py 生成。',
    ], [w + ('\t%d' % level[w] if level[w] > 1 else '') for w in ranked])


if __name__ == '__main__':
    main()
