#!/usr/bin/env python3
"""海峰五笔码表工具。

主码表是唯一的数据源，86、98 两版各分四档，共八个码表，每行“编码<Tab>字词”，同一编码的候选按上屏顺序排列：
  tables/haifengwubi86-none.txt、tables/haifengwubi98-none.txt       无词库：只有单字（含容错码和符号）
  tables/haifengwubi86-small.txt、tables/haifengwubi98-small.txt     小词库
  tables/haifengwubi86-medium.txt、tables/haifengwubi98-medium.txt   中词库
  tables/haifengwubi86-large.txt、tables/haifengwubi98-large.txt     大词库
四档的单字完全相同；无词库 ⊂ 小词库 ⊂ 中词库 ⊂ 大词库：较小一档每个编码下的全部条目，按原先后出现在较大一档里，
多出来的全是词组。macOS、Windows 输入法在设置里四档可选；Linux 的 IBus、Fcitx5 码表用中词库。
Linux 版的标识与发行版 ibus-table-chinese 里的海峰五笔相同（wubi-haifeng86、wubi-haifeng98）：IBus 码表就是提交给
上游的那一份，与它逐字节相同；IBus、Fcitx5 码表都与主码表的中词库逐条相同。
主码表不收与统一汉字重复的 CJK 兼容汉字（1,002 个，一经 Unicode 规范化就变成对应的统一汉字，校验时拦下）；
兼容汉字区里 U+FA0E 等 12 个本身就是统一汉字，照收。
造词正码表（tables/zhengma86.txt、tables/zhengma98.txt）每行“字<Tab>正码”，用户自造词时按它取码。
各平台的码表全部由本脚本生成，生成物一律不要手改。

用法：
  python3 tools/hfwb.py check            校验主码表，生成全部文本产物，再逐条反向还原比对
  python3 tools/hfwb.py build [--out D]  只生成文本产物（默认输出到 dist/）

只用 Python 标准库，Python 3.8 以上即可。
"""
import argparse
import datetime
import re
import struct
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSION_LINES = (ROOT / 'VERSION').read_text(encoding='utf-8').split()
VERSION = VERSION_LINES[0]
RELEASE_DATE = VERSION_LINES[1] if len(VERSION_LINES) > 1 else datetime.date.today().isoformat()
SERIAL = RELEASE_DATE.replace('-', '')  # YYYYMMDD，须小于 2^32

VALID_KEYS = 'abcdefghijklmnopqrstuvwxyz'
MAX_CODE = 4
CODE_RE = re.compile('^[a-z]{1,%d}$' % MAX_CODE)
AUTHOR = 'SUN Haifeng <okuc at 163.com>'

# Linux 输入法的标识，一经发布永不改动：改了用户升级后会多出一个输入法，自造词和设置也会丢。
# 与发行版 ibus-table-chinese 里的海峰五笔相同：86 沿用上游已有的表名、UUID 和状态栏符号“海”，98 是新增的，
# 同样提交上游。本项目的 Linux 安装包和发行版的包因此是同一个输入法，换装哪一个，自造词和设置都通用。
IDS = {
    '86': {'name': 'wubi-haifeng86', 'uuid': 'b9ecb257-6d22-46db-9ad2-7e0cebb69df3', 'symbol': '海'},
    '98': {'name': 'wubi-haifeng98', 'uuid': 'e5d878d4-ea85-4076-bd72-0b1cfc78bfdc', 'symbol': '峰'},
}

# 五笔构词规则，86、98 相同
RULES_IBUS = 'ce2:p11+p12+p21+p22;ce3:p11+p21+p31+p32;ca4:p11+p21+p31+p-11'
RULES_FCITX = ['e2=p11+p12+p21+p22', 'e3=p11+p21+p31+p32', 'a4=p11+p21+p31+n11']


class TableError(Exception):
    pass


TIERS = ('none', 'small', 'medium', 'large')          # 档位 0–3：无词库、小词库、中词库、大词库
TIER_NAMES = {'none': '无词库', 'small': '小词库', 'medium': '中词库', 'large': '大词库'}


def is_dup_compat(ch):
    """与某个统一汉字重复的 CJK 兼容汉字：有规范分解，一经规范化（NFC 等）就变成那个统一汉字。

    兼容汉字区里 U+FA0E、FA0F、FA11 等 12 个没有分解，本身就是统一汉字，不在此列。
    """
    return 'CJK COMPATIBILITY IDEOGRAPH' in unicodedata.name(ch, '') and bool(unicodedata.decomposition(ch))


def is_han(ch):
    """中日韩统一表意文字（含扩展区）和兼容表意文字。"""
    cp = ord(ch)
    return 0x3400 <= cp <= 0x4DBF or 0x4E00 <= cp <= 0x9FFF or 0xF900 <= cp <= 0xFAFF or 0x20000 <= cp <= 0x3FFFF


def is_symbol_phrase(word):
    """符号词组：两个以上码位、不含汉字的条目，如 ⫝̸（U+2ADD 加组合长斜线 U+0338，U+2ADC 的 NFC 形式）。
    按词组收（不进无词库），但它的编码是类别码和名称码，不由造词正码推出，也不进联想词表。"""
    return len(word) > 1 and not any(is_han(ch) for ch in word)


def check_word(word, where):
    """码表只收 NFC 规范化后保持不变的字符：规范化会变的字符，输入后经系统、网页一过就成了别的字符。"""
    if unicodedata.normalize('NFC', word) != word:
        raise TableError('%s 的 %s 经 NFC 规范化后变成 %s，码表不收' % (where, ' '.join('U+%04X' % ord(x) for x in word),
                                                          ' '.join('U+%04X' % ord(x) for x in unicodedata.normalize('NFC', word))))
    for ch in word:
        if is_dup_compat(ch):
            raise TableError('%s 含重复的兼容汉字 %s（U+%04X），它与 %s（U+%04X）规范等价，码表不收'
                             % (where, ch, ord(ch), unicodedata.normalize('NFC', ch), ord(unicodedata.normalize('NFC', ch))))
        nfc = unicodedata.normalize('NFC', ch)
        if nfc != ch:
            raise TableError('%s 含 %s（U+%04X），它经 NFC 规范化后变成 %s，码表不收'
                             % (where, ch, ord(ch), ' '.join('U+%04X' % ord(x) for x in nfc)))


def load(variant, tier='medium'):
    """读入某一档的主码表，返回 [(编码, 字词), ...]，保持文件顺序。"""
    path = ROOT / 'tables' / ('haifengwubi%s-%s.txt' % (variant, tier))
    rows = []
    with open(path, encoding='utf-8') as f:
        for n, line in enumerate(f, 1):
            line = line.rstrip('\n')
            if not line:
                raise TableError('%s:%d 空行' % (path.name, n))
            parts = line.split('\t')
            if len(parts) != 2:
                raise TableError('%s:%d 应为“编码<Tab>字词”两列' % (path.name, n))
            code, word = parts
            if not CODE_RE.match(code):
                raise TableError('%s:%d 编码不合法：%r' % (path.name, n, code))
            if not word or word != word.strip(' ') or '\r' in word:
                raise TableError('%s:%d 字词为空或首尾有空格：%r' % (path.name, n, word))
            check_word(word, '%s:%d' % (path.name, n))
            rows.append((code, word))
    return rows


def load_zhengma(variant):
    """读入造词正码表，返回 {字: 正码}。"""
    path = ROOT / 'tables' / ('zhengma%s.txt' % variant)
    zm = {}
    with open(path, encoding='utf-8') as f:
        for n, line in enumerate(f, 1):
            parts = line.rstrip('\n').split('\t')
            if len(parts) != 2 or len(parts[0]) != 1 or not CODE_RE.match(parts[1]):
                raise TableError('%s:%d 应为“字<Tab>正码”' % (path.name, n))
            if parts[0] in zm:
                raise TableError('%s:%d 字重复：%s' % (path.name, n, parts[0]))
            check_word(parts[0], '%s:%d' % (path.name, n))
            zm[parts[0]] = parts[1]
    return zm


def validate_zhengma(rows, zm, v):
    """词组里出现的每个字都要有造词正码，且该正码确是主码表里这个字的一条编码。"""
    pairs = set(rows)
    for ch, code in zm.items():
        if (code, ch) not in pairs:
            raise TableError('%s 版造词正码 %s %s 不在主码表里' % (v, ch, code))
    missing = sorted({ch for _, w in rows if len(w) > 1 and not is_symbol_phrase(w) for ch in w} - set(zm))
    if missing:
        raise TableError('%s 版词组用字缺造词正码：%s' % (v, ' '.join(missing[:20])))
    return '%s 版：造词正码 %d 字，覆盖全部词组用字' % (v, len(zm))


def validate(tables):
    """主码表校验：无重复条目，同码候选连续排列，86 与 98 单字字集相同。"""
    report = []
    singles, symbols = {}, {}
    for v, rows in tables.items():
        seen = set()
        last_code, finished = None, set()
        for code, word in rows:
            if (code, word) in seen:
                raise TableError('%s 版重复条目：%s %s' % (v, code, word))
            seen.add((code, word))
            if code != last_code:
                if code in finished:
                    raise TableError('%s 版编码 %s 的候选没有排在一起' % (v, code))
                if last_code is not None:
                    finished.add(last_code)
                last_code = code
        singles[v] = {w for _, w in rows if len(w) == 1}
        symbols[v] = {w for _, w in rows if is_symbol_phrase(w)}
        words = sum(1 for _, w in rows if len(w) > 1 and not is_symbol_phrase(w))
        sym = sum(1 for _, w in rows if is_symbol_phrase(w))
        report.append('%s 版：%d 条，单字 %d 个，词组 %d 条%s' % (v, len(rows), len(singles[v]), words,
                                                     '，另有符号词组 %d 个 %d 条' % (len(symbols[v]), sym) if sym else ''))
    if '86' in singles and '98' in singles and singles['86'] != singles['98']:
        diff = sorted(singles['86'] ^ singles['98'])[:20]
        raise TableError('86 与 98 单字字集不一致，例如：%s' % ' '.join(diff))
    if '86' in symbols and '98' in symbols and symbols['86'] != symbols['98']:
        raise TableError('86 与 98 符号词组不一致：%s' % ' '.join(sorted(symbols['86'] ^ symbols['98'])))
    return report


IBUS_MAX_CANDIDATES = 100   # ibus-table 每个编码最多列出这么多候选（best_candidates 的上限）


def validate_reach(rows, v):
    """IBus 只列出同码的前 100 个候选：每个单字（含符号）和符号词组都要在某个编码的前 100 个里。"""
    best = {}
    for code, words in grouped(rows):
        for i, w in enumerate(words):
            if (len(w) == 1 or is_symbol_phrase(w)) and (w not in best or i < best[w]):
                best[w] = i
    far = sorted((w for w, i in best.items() if i >= IBUS_MAX_CANDIDATES), key=lambda w: [ord(x) for x in w])
    if far:
        raise TableError('%s 版有 %d 个单字或符号在 IBus 里打不出来（每个编码下都排在第 %d 个之后），例如：%s'
                         % (v, len(far), IBUS_MAX_CANDIDATES, ' '.join('%s(%s)' % (w, '+'.join('U+%04X' % ord(x) for x in w)) for w in far[:20])))
    n = sum(1 for w in best if len(w) > 1)
    return '%s 版：每个单字（含符号）%s都在某个编码的前 %d 个候选里，IBus 下都能打出' % (v, '和符号词组' if n else '', IBUS_MAX_CANDIDATES)


def nest(inner, outer, v, inner_name, outer_name):
    """较小一档须完全包含在较大一档里：每个编码下的全部条目按原先后出现在较大一档里，多出来的只能是词组。
    返回较大一档里属于较小一档的条目集合。"""
    inner_groups = dict(grouped(inner))
    seen = set()
    for code, words in grouped(outer):
        pending = list(inner_groups.get(code, []))
        for word in words:
            if pending and pending[0] == word:
                pending.pop(0)
                seen.add((code, word))
            elif len(word) == 1:
                raise TableError('%s 版%s比%s多出单字：%s %s' % (v, outer_name, inner_name, code, word))
        if pending:
            raise TableError('%s 版编码 %s 的%s条目在%s里缺失或先后变了：%s' % (v, code, inner_name, outer_name, ' '.join(pending)))
    missing = set(inner_groups) - {code for code, _ in grouped(outer)}
    if missing:
        raise TableError('%s 版%s缺%s的编码：%s' % (v, outer_name, inner_name, ' '.join(sorted(missing)[:20])))
    return seen


def validate_tiers(tiers, v):
    """四档依次完全包含：无词库 ⊂ 小词库 ⊂ 中词库 ⊂ 大词库，无词库只有单字。
    返回按大词库顺序的 [(编码, 字词, 档), ...]（档 0 单字，1 小词库的词组，2 中词库才有的词组，3 大词库才有的词组）。"""
    for t in TIERS:
        validate({v + ' 版' + TIER_NAMES[t]: tiers[t]})
    if any(len(w) != 1 for _, w in tiers['none']):
        raise TableError('%s 版无词库里有词组' % v)
    for a, b in zip(TIERS, TIERS[1:]):
        nest(tiers[a], tiers[b], v, TIER_NAMES[a], TIER_NAMES[b])
    in_small = set(tiers['small']); in_medium = set(tiers['medium'])
    leveled = []
    for code, word in tiers['large']:
        lv = 0 if len(word) == 1 else 1 if (code, word) in in_small else 2 if (code, word) in in_medium else 3
        leveled.append((code, word, lv))
    n = {t: len(tiers[t]) for t in TIERS}
    w = {t: sum(1 for _, x in tiers[t] if len(x) > 1 and not is_symbol_phrase(x)) for t in TIERS}
    sym = {t: sum(1 for _, x in tiers[t] if is_symbol_phrase(x)) for t in TIERS}
    report = '%s 版四档依次完全包含：无词库 %d 条；小词库 %d 条（词组 %d）；中词库 %d 条（词组 %d）；大词库 %d 条（词组 %d）' % (
        v, n['none'], n['small'], w['small'], n['medium'], w['medium'], n['large'], w['large'])
    if any(sym.values()):
        report += '；符号词组小、中、大词库各 %d 条' % sym['small'] if sym['small'] == sym['medium'] == sym['large'] else \
                  '；符号词组各档 %s 条' % '、'.join(str(sym[t]) for t in TIERS)
    return leveled, report


def filter_level(leveled, max_level):
    """取某一档：0 无词库，1 小词库，2 中词库，3 大词库。"""
    return [(code, word) for code, word, lv in leveled if lv <= max_level]


def grouped(rows):
    """按编码分组，组内保持上屏顺序。"""
    out, cur, buf = [], None, []
    for code, word in rows:
        if code != cur:
            if buf:
                out.append((cur, buf))
            cur, buf = code, []
        buf.append(word)
    if buf:
        out.append((cur, buf))
    return out


# ---------------------------------------------------------------- IBus
IBUS_HEAD = '''### 海峰五笔{v} 码表（ibus-table）
### 由 haifengwubi 项目的 tools/hfwb.py 从主码表生成，请勿手改。
### https://github.com/haifengwubi/haifengwubi
###
### Changelog
### Ding-Yi Chen <dchen at redhat.com>
###     - Initial ibus-table-chinese packaging.
### SUN Haifeng <okuc at 163.com>
###     - Original Haifeng Wubi author
###     - Haifeng Wubi v{version}: new code table and mid-size lexicon

BEGIN_DEFINITION
LICENSE = BSD-3-Clause
AUTHOR = {author}
UUID = {uuid}
SERIAL_NUMBER = {serial}
ICON = {name}.svg
NAME = {ename}
NAME.zh_CN = {cname}
NAME.zh_TW = {tname}
NAME.zh_HK = {tname}
LANGUAGES = zh_CN,zh_SG,zh_TW,zh_HK
### cm4：显示全部字符且不按简繁重排，保持码表设定的上屏顺序
LANGUAGE_FILTER = cm4
SYMBOL = {symbol}
STATUS_PROMPT = {symbol}
DEF_FULL_WIDTH_PUNCT = TRUE
DEF_FULL_WIDTH_LETTER = FALSE
MAX_KEY_LENGTH = {maxkey}
VALID_INPUT_CHARS = {keys}
USER_CAN_DEFINE_PHRASE = TRUE
PINYIN_MODE = TRUE
SUGGESTION_MODE = TRUE
### 默认按使用频度调序：常用的候选往前排，从不改选的词序不受影响；用户可在设置里关掉
DYNAMIC_ADJUST = TRUE
RULES = {rules}
END_DEFINITION
'''


def ibus_body(rows):
    """ibus-table 按 freq 降序排同码候选，用组内名次换算 freq，保住上屏顺序。"""
    lines = []
    for code, words in grouped(rows):
        for rank, word in enumerate(words):
            lines.append('%s\t%s\t%d' % (code, word, max(1, 100000 - rank)))
    return lines


def ibus_head(v):
    ids = IDS[v]
    return IBUS_HEAD.format(
        v=v, version=VERSION, author=AUTHOR, uuid=ids['uuid'], serial=SERIAL,
        name=ids['name'], symbol=ids['symbol'],          # 86 沿用上游的“海”，98 用“峰”：与海峰笔画的“笔”“画”合起来是“海峰笔画”
        ename='WuBiHaifeng%s' % v, cname='海峰五笔%s' % v, tname='海峰五筆%s' % v,
        maxkey=MAX_CODE, keys=VALID_KEYS, rules=RULES_IBUS)


def ibus_gouci(zm):
    """构词码：明确给出每个字的造词正码，避免 ibus-table 自己拿“最长编码”去猜。"""
    return ['BEGIN_GOUCI'] + ['%s\t%s' % (ch, code) for ch, code in sorted(zm.items(), key=lambda kv: (kv[1], ord(kv[0])))
                             if not ch.isspace()] + ['END_GOUCI']


def ibus_trio(rows, zm, v):
    """上游 ibus-table-chinese 的三件套 .head / .UTF-8 / .tail 的内容，与中词库逐条相同。

    上游不收与统一汉字重复的兼容汉字（见 https://github.com/kaio/ibus-table/issues/76），主码表本来就不收；
    兼容汉字区里本身就是统一汉字的 12 个照收。
    """
    return {'.head': ibus_head(v) + 'BEGIN_TABLE\n',
            '.UTF-8': '\n'.join(ibus_body(rows)) + '\n',
            '.tail': 'END_TABLE\n' + '\n'.join(ibus_gouci(zm)) + '\n'}


UPSTREAM_DIR = Path('upstream') / 'ibus-table-chinese' / 'tables' / 'wubi-haifeng'


def build_ibus(rows, zm, v, out):
    """IBus 码表：上游三件套，以及按上游的做法（cat .head .UTF-8 .tail）拼成的 Linux 安装包用的码表源文件。"""
    name = IDS[v]['name']
    trio = ibus_trio(rows, zm, v)
    d_up = out / UPSTREAM_DIR
    d_up.mkdir(parents=True, exist_ok=True)
    for ext, text in trio.items():
        (d_up / (name + ext)).write_text(text, encoding='utf-8')
    d = out / 'linux' / 'ibus'
    d.mkdir(parents=True, exist_ok=True)
    (d / (name + '.txt')).write_text(''.join(trio[ext] for ext in ('.head', '.UTF-8', '.tail')), encoding='utf-8')
    return [d / (name + '.txt')]


def parse_ibus_gouci(path):
    zm, inside = {}, False
    for line in path.read_text(encoding='utf-8').split('\n'):
        if line == 'BEGIN_GOUCI':
            inside = True
            continue
        if line == 'END_GOUCI':
            break
        if inside and line:
            ch, code = line.split('\t')
            zm[ch] = code
    return zm


def parse_ibus(path):
    rows, inside = [], False
    for line in path.read_text(encoding='utf-8').split('\n'):
        if line == 'BEGIN_TABLE':
            inside = True
            continue
        if line == 'END_TABLE':
            break
        if inside and line:
            code, word, freq = line.split('\t')
            rows.append((code, word, int(freq)))
    # 按 ibus-table 的排序（freq 降序）还原同码顺序
    order = {}
    for i, (code, word, freq) in enumerate(rows):
        order.setdefault(code, []).append((-freq, i, word))
    out = []
    for code in dict.fromkeys(c for c, _, _ in rows):
        out.extend((code, w) for _, _, w in sorted(order[code]))
    return out


# ---------------------------------------------------------------- Fcitx5
FCITX_CONF = '''[InputMethod]
Name=Haifeng Wubi {v}
Name[zh_CN]=海峰五笔{v}
Name[zh_TW]=海峰五筆{v}
Icon=fcitx-{name}
Label={symbol}
LangCode=zh_CN
Addon=table
Configurable=True

[Table]
File=table/{name}.main.dict
AutoSelect=True
AutoSelectLength=-1
NoMatchAutoSelectLength=-1
NoSortInputLength=2
Hint=True
# 按使用频度调序：常用的候选往前排，从不改选的词序不受影响；一二码不调序（NoSortInputLength=2）
OrderPolicy=Freq
UseFullWidth=True
QuickPhraseKey=semicolon
AutoPhraseLength=4
SaveAutoPhraseAfter=3
# 不用系统语言模型：它会按自己的词频重排同码候选，打乱码表设定的次序
UseSystemLanguageModel=False
UseContextRelatedOrder=False
QuickPhraseText=ABCDEFGHIJLKLMNOPQRSTUVWXYZ
HintSeparator=

[Table/PrevPage]
0=Up
1=minus

[Table/NextPage]
0=Down
1=equal

[Table/PrevCandidate]
0=Left

[Table/NextCandidate]
0=Right

[Table/SecondCandidate]
0=semicolon

[Table/ThirdCandidate]
0=apostrophe
'''


def build_fcitx5(rows, zm, v, out):
    d = out / 'linux' / 'fcitx5'
    d.mkdir(parents=True, exist_ok=True)
    name = IDS[v]['name']
    head = ['KeyCode=' + VALID_KEYS, 'Length=%d' % MAX_CODE, 'ConstructPhrase=^', '[Rule]'] + RULES_FCITX + ['[Data]']
    construct = ['^%s %s' % (code, ch) for ch, code in sorted(zm.items(), key=lambda kv: (kv[1], ord(kv[0])))]
    src = d / (name + '.txt')
    src.write_text('\n'.join(head + ['%s %s' % cw for cw in rows] + construct) + '\n', encoding='utf-8')
    (d / (name + '.conf')).write_text(FCITX_CONF.format(v=v, name=name, symbol=IDS[v]['symbol']), encoding='utf-8')
    return [src]


def parse_fcitx5(path):
    rows, inside = [], False
    for line in path.read_text(encoding='utf-8').split('\n'):
        if line == '[Data]':
            inside = True
            continue
        if inside and line and not line.startswith('^'):
            code, word = line.split(' ', 1)
            rows.append((code, word))
    return rows


def parse_fcitx5_construct(path):
    zm = {}
    for line in path.read_text(encoding='utf-8').split('\n'):
        if line.startswith('^'):
            code, ch = line[1:].split(' ', 1)
            zm[ch] = code
    return zm


# ---------------------------------------------------------------- macOS 系统码表引擎
def build_macos(rows, v, out):
    """.inputplugin：苹果文档规定 UTF-16 编码；同码多个候选用 DELIMITER 分隔。"""
    d = out / 'macos'
    d.mkdir(parents=True, exist_ok=True)
    for _, word in rows:
        if ',' in word:
            raise TableError('字词含半角逗号，不能用作 .inputplugin 分隔符：%r' % word)
    lines = [
        'METHOD: TABLE',
        'ENCODE: SC',
        'PROMPT: 海峰五笔%s' % v,
        'DELIMITER: ,',
        'VERSION: %s' % VERSION,
        'MAXINPUTCODE: %d' % MAX_CODE,
        'VALIDINPUTKEY: ' + VALID_KEYS,
        'BEGINCHARACTER',
    ]
    lines += ['%s\t%s' % (code, ','.join(words)) for code, words in grouped(rows)]
    lines.append('ENDCHARACTER')
    plug = d / ('haifengwubi%s.inputplugin' % v)
    plug.write_text('\n'.join(lines) + '\n', encoding='utf-16')  # 带 BOM
    # .cin（UTF-8），macOS 同样支持
    cin = ['%gen_inp', '%ename HaifengWubi' + v, '%cname 海峰五笔' + v, '%selkey 1234567890',
           '%keyname begin'] + ['%s %s' % (k, k) for k in VALID_KEYS] + ['%keyname end', '%chardef begin']
    cin += ['%s %s' % cw for cw in rows] + ['%chardef end']
    (d / ('haifengwubi%s.cin' % v)).write_text('\n'.join(cin) + '\n', encoding='utf-8')
    return [plug, d / ('haifengwubi%s.cin' % v)]


def parse_inputplugin(path):
    rows, inside = [], False
    for line in path.read_text(encoding='utf-16').split('\n'):
        if line == 'BEGINCHARACTER':
            inside = True
            continue
        if line == 'ENDCHARACTER':
            break
        if inside and line:
            code, words = line.split('\t', 1)
            rows.extend((code, w) for w in words.split(','))
    return rows


def parse_cin(path):
    rows, inside = [], False
    for line in path.read_text(encoding='utf-8').split('\n'):
        if line == '%chardef begin':
            inside = True
            continue
        if line == '%chardef end':
            break
        if inside and line:
            code, word = line.split(' ', 1)
            rows.append((code, word))
    return rows


# ---------------------------------------------------------------- Windows
def build_windows(leveled, v, out):
    """Windows 输入法用的二进制码表（.hfwb 第 2 版），格式见 platforms/windows/tsf/HfwbTable.h。

    收大词库的全部条目，每条带一个字节的档位（0 单字，1 小词库的词组，2 中词库才有的词组，3 大词库才有的词组），
    输入法按设置里的词库档位筛选。编码按字节序升序排列（不足 4 位补 0），供二分查找；同码候选保持上屏顺序。
    """
    d = out / 'windows'
    d.mkdir(parents=True, exist_ok=True)
    groups = []
    for code, word, lv in leveled:
        if not groups or groups[-1][0] != code:
            groups.append((code, []))
        groups[-1][1].append((word, lv))
    groups.sort(key=lambda cw: cw[0].encode('ascii').ljust(4, b'\0'))
    codes, offsets, levels, blob = [], [], [], []
    units = first = 0
    for code, entries in groups:
        codes.append(struct.pack('<4sII', code.encode('ascii').ljust(4, b'\0'), first, len(entries)))
        for word, lv in entries:
            enc = word.encode('utf-16-le')
            offsets.append(units)
            levels.append(lv)
            blob.append(enc)
            units += len(enc) // 2
        first += len(entries)
    offsets.append(units)
    level_bytes = bytes(levels) + b'\0' * (-len(levels) % 4)
    header = struct.pack('<4sIIII12x', b'HFWB', 2, len(groups), first, units)
    path = d / ('haifengwubi%s.hfwb' % v)
    path.write_bytes(header + b''.join(codes) + struct.pack('<%dI' % len(offsets), *offsets) + level_bytes + b''.join(blob))
    return path


def parse_hfwb(path):
    """读回 .hfwb，返回按编码排列的 [(编码, 字词, 档), ...]，并检查编码确为升序。"""
    data = path.read_bytes()
    magic, ver, n, m, units = struct.unpack_from('<4sIIII', data, 0)
    if magic != b'HFWB' or ver != 2:
        raise TableError('%s 文件头不对' % path.name)
    codes = [struct.unpack_from('<4sII', data, 32 + 12 * i) for i in range(n)]
    keys = [c[0] for c in codes]
    if keys != sorted(keys) or len(set(keys)) != len(keys):
        raise TableError('%s 编码没有按升序排列' % path.name)
    base = 32 + 12 * n
    offsets = struct.unpack_from('<%dI' % (m + 1), data, base)
    if offsets[-1] != units:
        raise TableError('%s 字串区长度不对' % path.name)
    level_base = base + 4 * (m + 1)
    levels = data[level_base: level_base + m]
    blob = level_base + m + (-m % 4)
    if len(data) != blob + 2 * units:
        raise TableError('%s 文件长度不对' % path.name)
    words = [data[blob + 2 * offsets[i]: blob + 2 * offsets[i + 1]].decode('utf-16-le') for i in range(m)]
    out = []
    for key, first, count in codes:
        code = key.rstrip(b'\0').decode('ascii')
        out.extend((code, words[i], levels[i]) for i in range(first, first + count))
    return out


def build_macos_lex(leveled, v, out):
    """macOS 输入法用的码表：每行“编码<Tab>字词<Tab>档”（档 0–3 同 Windows），按大词库顺序，输入法按设置里的词库档位筛选。"""
    d = out / 'macos'
    d.mkdir(parents=True, exist_ok=True)
    path = d / ('haifengwubi%s.lex' % v)
    path.write_text(''.join('%s\t%s\t%d\n' % row for row in leveled), encoding='utf-8')
    return path


def parse_macos_lex(path):
    rows = []
    for line in path.read_text(encoding='utf-8').splitlines():
        code, word, lv = line.split('\t')
        rows.append((code, word, int(lv)))
    return rows


EXTRAS = ROOT / 'tables' / 'extras'


def read_extra_lines(name):
    """tables/extras/ 下的数据文件：去掉 # 开头的说明行。"""
    text = (EXTRAS / name).read_text(encoding='utf-8')
    return [line for line in text.splitlines() if line and not line.startswith('#')]


def utf16_key(word):
    """按 UTF-16 码元逐个比较的排序键，与 Windows 输入法里的二分查找一致。"""
    data = word.encode('utf-16-le')
    return struct.unpack('<%dH' % (len(data) // 2), data)


def build_windows_extras(out):
    """Windows 输入法的附加数据：联想词表（.hfwa，格式见 platforms/windows/tsf/HfwbData.cpp）和字符集过滤用的字集。"""
    d = out / 'windows'
    d.mkdir(parents=True, exist_ok=True)
    entries = [line.split('\t') for line in read_extra_lines('assoc.txt')]
    words = [e[0] for e in entries]
    level = [int(e[1]) if len(e) > 1 else 1 for e in entries]          # 1 小词库，2 中词库才有，3 大词库才有
    if len(set(words)) != len(words):
        raise TableError('assoc.txt 有重复的词')
    ranked = sorted(range(len(words)), key=lambda i: utf16_key(words[i]))
    offsets, ranks, blob = [], [], []
    units = 0
    for i in ranked:
        enc = words[i].encode('utf-16-le')
        offsets.append(units)
        ranks.append(i | {1: 0, 2: 0x40000000, 3: 0x80000000}[level[i]])   # 最高位标“大词库才有”，次高位标“中词库才有”
        blob.append(enc)
        units += len(enc) // 2
    offsets.append(units)
    header = struct.pack('<4sIII16x', b'HFWA', 1, len(words), units)
    path = d / 'haifengwubi.hfwa'
    path.write_bytes(header + struct.pack('<%dI' % len(offsets), *offsets)
                     + struct.pack('<%dI' % len(ranks), *ranks) + b''.join(blob))
    for name in ('tghz2013.txt', 'gbk.txt'):
        (d / name).write_bytes((EXTRAS / name).read_bytes())
    return path


def parse_hfwa(path):
    """读回 .hfwa，按词频名次还原词表，并检查排序。"""
    data = path.read_bytes()
    magic, ver, n, units = struct.unpack_from('<4sIII', data, 0)
    if magic != b'HFWA' or ver != 1:
        raise TableError('%s 文件头不对' % path.name)
    offsets = struct.unpack_from('<%dI' % (n + 1), data, 32)
    ranks = struct.unpack_from('<%dI' % n, data, 32 + 4 * (n + 1))
    blob = 32 + 4 * (n + 1) + 4 * n
    if offsets[-1] != units or len(data) != blob + 2 * units:
        raise TableError('%s 长度不对' % path.name)
    words = [data[blob + 2 * offsets[i]: blob + 2 * offsets[i + 1]].decode('utf-16-le') for i in range(n)]
    keys = [utf16_key(w) for w in words]
    if keys != sorted(keys):
        raise TableError('%s 词没有按 UTF-16 升序排列' % path.name)
    restored = [None] * n
    for w, r in zip(words, ranks):
        restored[r & 0x3FFFFFFF] = w + ('\t3' if r & 0x80000000 else '\t2' if r & 0x40000000 else '')
    return restored


# ---------------------------------------------------------------- 主流程
def build(out):
    tables = {v: load(v) for v in ('86', '98')}                       # 中词库：Linux 码表和 macOS 轻量版用它
    tiers = {v: {t: (tables[v] if t == 'medium' else load(v, t)) for t in TIERS} for v in tables}
    zms = {v: load_zhengma(v) for v in tables}
    report = validate(tables)
    report += [validate_zhengma(tables[v], zms[v], v) for v in tables]
    report += [validate_reach(tables[v], v) for v in tables]
    leveled = {}
    for v in tables:
        leveled[v], line = validate_tiers(tiers[v], v)
        report.append(line)
        report.append(validate_zhengma(tiers[v]['large'], zms[v], v + ' 版大词库').replace('版大词库 版', '版大词库'))
    made = {}
    for v, rows in tables.items():
        made[v] = {
            'ibus': build_ibus(rows, zms[v], v, out)[0],
            'fcitx5': build_fcitx5(rows, zms[v], v, out)[0],
            'macos': build_macos(rows, v, out),
            'lex': build_macos_lex(leveled[v], v, out),
            'windows': build_windows(leveled[v], v, out),
            'zm': zms[v],
            'tiers': tiers[v],
            'leveled': leveled[v],
        }
    made['extras'] = build_windows_extras(out)
    return tables, report, made


def roundtrip(tables, made):
    """把生成物逐条还原，与主码表比对：条目、顺序都必须一致。"""
    msgs = []
    for v, rows in tables.items():
        checks = {
            'fcitx5': parse_fcitx5(made[v]['fcitx5']),
            'inputplugin': parse_inputplugin(made[v]['macos'][0]),
            'cin': parse_cin(made[v]['macos'][1]),
        }
        zm_ibus = {ch: c for ch, c in made[v]['zm'].items() if not ch.isspace()}
        if parse_ibus_gouci(made[v]['ibus']) != zm_ibus or parse_fcitx5_construct(made[v]['fcitx5']) != made[v]['zm']:
            raise TableError('%s 版造词正码还原后不一致' % v)
        # IBus：Linux 安装包用的码表源文件就是上游三件套按序拼接，与中词库逐条相同
        up = made[v]['ibus'].parent.parent.parent / UPSTREAM_DIR / IDS[v]['name']
        trio = ''.join(Path(str(up) + ext).read_text(encoding='utf-8') for ext in ('.head', '.UTF-8', '.tail'))
        if made[v]['ibus'].read_text(encoding='utf-8') != trio:
            raise TableError('%s 版 Linux 的 IBus 码表与提交上游的三件套拼接结果不一致' % v)
        if parse_ibus(made[v]['ibus']) != rows:
            raise TableError('%s 版 IBus 码表还原后与中词库不一致' % v)
        for k, got in checks.items():
            if got != rows:
                bad = next((i for i, (a, b) in enumerate(zip(got, rows)) if a != b), min(len(got), len(rows)))
                raise TableError('%s 版 %s 还原后与主码表不一致，第 %d 条起' % (v, k, bad + 1))
        expect = {i: made[v]['tiers'][t] for i, t in enumerate(TIERS)}
        win = parse_hfwb(made[v]['windows'])
        lex = parse_macos_lex(made[v]['lex'])
        if lex != made[v]['leveled']:
            raise TableError('%s 版 macOS 码表还原后与主码表不一致' % v)
        for level, want in expect.items():
            if filter_level(lex, level) != want:
                raise TableError('%s 版 macOS 码表第 %d 档与主码表不一致' % (v, level))
            if dict(grouped(sorted(filter_level(win, level), key=lambda cw: cw[0]))) != dict(grouped(sorted(want, key=lambda cw: cw[0]))):
                raise TableError('%s 版 Windows 码表第 %d 档与主码表不一致' % (v, level))
        msgs.append('%s 版：Fcitx5、.inputplugin、.cin 逐条还原一致，造词正码一致；macOS、Windows 码表无词库、小词库、中词库、大词库四档逐条还原一致；'
                    'IBus 码表与提交上游的三件套逐字节相同，与中词库逐条一致' % v)
    lines = read_extra_lines('assoc.txt')
    if parse_hfwa(made['extras']) != lines:
        raise TableError('Windows 联想词表还原后与 assoc.txt 不一致')
    tier_words = {t: {w for v in tables for _, w in made[v]['tiers'][t] if len(w) >= 2 and not is_symbol_phrase(w)} for t in TIERS}
    want = {w: 3 for w in tier_words['large']}
    want.update({w: 2 for w in tier_words['medium']})
    want.update({w: 1 for w in tier_words['small']})
    got = {}
    for line in lines:
        parts = line.split('\t')
        got[parts[0]] = int(parts[1]) if len(parts) > 1 else 1
    if got != want:
        raise TableError('assoc.txt 与码表里的词语或档位不一致，请重跑 tools/make_extras.py')
    c = {k: sum(1 for x in got.values() if x == k) for k in (1, 2, 3)}
    msgs.append('联想词表 %d 词（小词库 %d，中词库另有 %d，大词库另有 %d），与码表词语一致；Windows 联想词表还原一致' % (len(lines), c[1], c[2], c[3]))
    return msgs


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('cmd', choices=['check', 'build'])
    ap.add_argument('--out', default=str(ROOT / 'dist'))
    a = ap.parse_args()
    out = Path(a.out)
    try:
        tables, report, made = build(out)
        print('海峰五笔 %s（%s）' % (VERSION, RELEASE_DATE))
        print('\n'.join(report))
        if a.cmd == 'check':
            print('\n'.join(roundtrip(tables, made)))
        print('输出目录：%s' % out)
    except TableError as e:
        print('错误：%s' % e, file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
