#!/usr/bin/env bash
# 在发行版的容器里实测 Linux 安装包（CI 里以 root 身份运行，见 .github/workflows/ci.yml）。
#
# 重点是与发行版自带的海峰五笔的配合。发行版的 ibus-table-chinese，1.8.15 及以前只有 86 版（2005 年的源码表），
# 1.8.16 起是 v10，86、98 两版都有，还可能与本项目的安装包恰好是同一版（1.8.17 里是 10.0.1）；各种情形都要对：
#   1. 装发行版自带的；2. 装本项目的包：发行版的被换下（deb 改名挪开，rpm 整包换下），极点五笔等其他码表不动；
#   3. 发行版的包重装、升级，本项目的码表不受影响；4. 卸载本项目的包：发行版自带的复原；
#   5. 反过来先装本项目的包、再装发行版的包；6. 全部卸载，不留残余；
#   7. 从最新的正式版升级，用户的自造词和调频记录都留着，打过的码出的是新次序。
# 每一步都核对：码表文件是谁的、ibus-table 列出的输入法（每个只出现一次，名称、符号、图标对）、码表内容与源文件逐条一致
# （用本机的 ibus-table、libime 读出来比），以及包管理器自己的校验。
#
# 用法：tools/test_linux_packages.sh 安装包目录 [ibus|fcitx5]（默认两个都测）
# 环境变量 OLD 指最新正式版的安装包所在目录；没有设，或目录里没有相应的包，就不测升级。
set -euo pipefail

PKGS="$(cd "$1" && pwd)"
WHICH="${2:-all}"
OLD="$(cd "${OLD:-/nonexistent}" 2>/dev/null && pwd || true)"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SERIAL="$(sed -n 2p "$ROOT/VERSION" | tr -d -)"      # 本项目码表的 SERIAL_NUMBER；发行版自带的若是同一版，也是这个号
T=/usr/share/ibus-table/tables
I=/usr/share/ibus-table/icons
M=/usr/share/metainfo
F=/usr/local/share/fcitx5       # 本项目的 Fcitx5 码表和配置放在这里，与发行版的 /usr/share/fcitx5 分开
OURS=ibus-table-wubi-haifeng
OURS_FCITX=fcitx5-table-wubi-haifeng
. /etc/os-release
echo "== $PRETTY_NAME"

fail() { echo "失败：$*" >&2; exit 1; }
ok() { echo "  ✓ $*"; }
step() { echo; echo "== $*"; }

if command -v apt-get >/dev/null; then
  PM=apt; EXT=deb; DISTRO=ibus-table-wubi; JIDIAN=ibus-table-wubi
  export DEBIAN_FRONTEND=noninteractive
elif command -v dnf >/dev/null; then
  PM=dnf; EXT=rpm; DISTRO=ibus-table-chinese-wubi-haifeng; JIDIAN=ibus-table-chinese-wubi-jidian
elif command -v zypper >/dev/null; then
  PM=zypper; EXT=rpm; DISTRO=ibus-table-chinese-wubi-haifeng; JIDIAN=ibus-table-chinese-wubi-jidian
else
  fail "不认识的发行版"
fi

pm() {  # pm 动作 包…；出错时显示包管理器的输出
  local act=$1 out; shift
  case $act in
    has|installed) _pm "$act" "$@"; return ;;
  esac
  out=$(_pm "$act" "$@" 2>&1) || { echo "$out" | tail -n 30 >&2; return 1; }
}
_pm() {
  local act=$1; shift
  case $PM:$act in
    apt:refresh) apt-get update -qq ;;
    apt:install) apt-get install -y -qq --no-install-recommends "$@" ;;
    apt:reinstall) apt-get install -y -qq --reinstall "$@" ;;
    apt:remove) apt-get purge -y -qq "$@" ;;
    apt:upgrade) apt-get upgrade -y -qq || echo "  （系统升级没有完全成功，不影响本项检查）" ;;
    apt:has) apt-cache show "$1" >/dev/null 2>&1 ;;
    apt:installed) dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'ok installed' ;;
    dnf:refresh) dnf -q -y makecache ;;
    dnf:install) dnf -q -y install "$@" ;;
    dnf:reinstall) dnf -q -y reinstall "$@" ;;
    dnf:remove) dnf -q -y remove "$@" ;;
    dnf:upgrade) { dnf -q -y upgrade && dnf -q -y distro-sync; } || echo "  （系统升级没有完全成功，不影响本项检查）" ;;
    dnf:has) dnf -q repoquery "$1" 2>/dev/null | grep -q . ;;
    dnf:installed) rpm -q "$1" >/dev/null 2>&1 ;;
    zypper:refresh) zypper -n -q --gpg-auto-import-keys refresh ;;
    zypper:install) zypper -n -q install --allow-unsigned-rpm --no-recommends "$@" ;;
    zypper:reinstall) zypper -n -q install --force "$@" ;;
    zypper:remove) zypper -n -q remove "$@" ;;
    zypper:upgrade) zypper -n -q update || echo "  （系统升级没有完全成功，不影响本项检查）" ;;
    zypper:has) zypper -n -q search -x "$1" >/dev/null 2>&1 ;;
    zypper:installed) rpm -q "$1" >/dev/null 2>&1 ;;
  esac
}

# ---------------------------------------------------------------- 检查用的小工具
serial() {  # 码表的 SERIAL_NUMBER
  python3 -c 'import sqlite3, sys; db = sqlite3.connect("file:%s?mode=ro" % sys.argv[1], uri=True); print(dict(db.execute("select attr, val from ime"))["serial_number"])' "$1"
}
is_from() {  # 文件 $2 是不是包 $1 里的那一份。看包管理器的记录，不看码表的内容：两边的码表可能是同一版
  if [ $PM = apt ]; then      # 比包里登记的 md5；改名挪开的 .distrib 按原来的路径查
    local want
    want=$(awk -v f="${2%.distrib}" '"/" $2 == f { print $1 }' "/var/lib/dpkg/info/$1.md5sums")
    [ -n "$want" ] && [ "$(md5sum < "$2" | cut -d' ' -f1)" = "$want" ]
  else
    [ "$(rpm -qf --qf '%{NAME}\n' "$2" 2>/dev/null)" = "$1" ]
  fi
}
expect_ours() { for f in "$@"; do [ -f "$f" ] && is_from $OURS "$f" && [ "$(serial "$f")" = "$SERIAL" ] || fail "$f 应是本项目的 v10 码表"; done; ok "本项目的码表在位：$(echo "$@" | sed "s#$T/##g")"; }
expect_distro() { for f in "$@"; do [ -f "$f" ] && is_from $DISTRO "$f" || fail "$f 应是发行版自带的码表"; done; ok "发行版自带的码表在位：$(echo "$@" | sed "s#$T/##g")"; }
distro_versions() { local v; for v in 86 98; do [ ! -f "$T/wubi-haifeng$v.db" ] || printf '%s ' $v; done; }   # 只装着发行版的包时，它带哪几版
dbs() { local v; for v in $DV; do echo "$T/wubi-haifeng$v.db"; done; }                                        # 发行版带的那几版的码表文件
distro_engines() { local v; for v in $DV; do echo "table:wubi-haifeng$v"; done; }
expect_gone() { for f in "$@"; do [ ! -e "$f" ] || fail "$f 不应存在"; done; ok "没有残留：$(echo "$@" | sed "s#/usr/share/##g")"; }
expect_our_icons() {
  grep -qi 183c78 "$I/wubi-haifeng86.svg" && grep -qi 8b1e1e "$I/wubi-haifeng98.svg" || fail "图标不是本项目的（86 深蓝、98 深红）"
  ok "图标是本项目的：86 深蓝、98 深红"
}

engines() {  # ibus-table 列出的海峰五笔：引擎名、显示名、符号、图标
  local exe
  exe=$(sed -n "s/.*<engines exec=['\"]\([^'\"]*\)['\"].*/\1/p" /usr/share/ibus/component/table.xml)
  LC_ALL=C.UTF-8 $exe 2>/dev/null | python3 -c '
import sys, xml.etree.ElementTree as ET
for e in ET.fromstring(sys.stdin.buffer.read()).iter("engine"):
    if "haifeng" in e.findtext("name"):
        print(e.findtext("name"), e.findtext("longname"), e.findtext("symbol"), e.findtext("icon"))'
}
expect_engines() {  # $@ = 应列出的引擎名
  local got want
  got=$(engines | cut -d' ' -f1 | sort | tr '\n' ' ')
  want=$([ $# -eq 0 ] || printf '%s\n' "$@" | sort | tr '\n' ' ')
  [ "$got" = "$want" ] || fail "ibus-table 列出的海峰五笔是 [$got]，应为 [$want]"
  ok "ibus-table 列出的海峰五笔各一个：$got"
}
expect_our_engines() {
  expect_engines table:wubi-haifeng86 table:wubi-haifeng98
  engines | grep -qx "table:wubi-haifeng86 WuBiHaifeng86 海 $I/wubi-haifeng86.svg" || fail "86 版的显示名、符号或图标不对：$(engines)"
  engines | grep -qx "table:wubi-haifeng98 WuBiHaifeng98 峰 $I/wubi-haifeng98.svg" || fail "98 版的显示名、符号或图标不对：$(engines)"
  ok "显示名、状态栏符号（海、峰）、图标路径正确"
}

DIST=/tmp/hfwb-dist
expect_ibus_content() {  # 装好的码表与码表源文件逐条一致（编码、字词、频度、造词正码）
  [ -d $DIST ] || python3 "$ROOT/tools/hfwb.py" build --out $DIST >/dev/null
  python3 - "$T" "$DIST/linux/ibus" <<'PY'
import sqlite3, sys
from pathlib import Path
for v in ('86', '98'):
    db = sqlite3.connect('file:%s/wubi-haifeng%s.db?mode=ro' % (sys.argv[1], v), uri=True)
    got = sorted(db.execute('select tabkeys, phrase, freq from phrases'))
    gouci = sorted(db.execute('select goucima, zi from goucima'))
    want, want_gouci, part = [], [], None
    for line in Path(sys.argv[2], 'wubi-haifeng%s.txt' % v).read_text(encoding='utf-8').split('\n'):
        if line in ('BEGIN_TABLE', 'BEGIN_GOUCI'):
            part = line
        elif line in ('END_TABLE', 'END_GOUCI'):
            part = None
        elif part == 'BEGIN_TABLE' and line:
            c, w, f = line.split('\t')
            want.append((c, w, int(f)))
        elif part == 'BEGIN_GOUCI' and line:
            ch, c = line.split('\t')
            want_gouci.append((c, ch))
    if got != sorted(want) or gouci != sorted(want_gouci):
        sys.exit('wubi-haifeng%s.db 的内容与码表源文件不一致：%d/%d 条，造词正码 %d/%d' % (v, len(got), len(want), len(gouci), len(want_gouci)))
    print('  ✓ wubi-haifeng%s.db 与码表源文件逐条一致：%d 条，造词正码 %d 字' % (v, len(got), len(gouci)))
PY
}

expect_ibus_engine_view() {  # 用本机 ibus-table 自己的查询代码：新用户默认显示全部字符（cm4），每个符号（含 ⫝̸ 这样的符号词组）都在某个编码的前 100 个候选里
  [ -d $DIST ] || python3 "$ROOT/tools/hfwb.py" build --out $DIST >/dev/null
  python3 - "$T" "$DIST/linux/ibus" <<'PY'
import os, shutil, sys, tempfile
from pathlib import Path
sys.path.insert(0, '/usr/share/ibus-table/engine')
os.environ.setdefault('XDG_DATA_HOME', tempfile.mkdtemp())
import tabsqlitedb
HAN = [(0x3400, 0x4DBF), (0x4E00, 0x9FFF), (0xF900, 0xFAFF), (0x20000, 0x3FFFF), (0x2E80, 0x2FDF), (0x31C0, 0x31EF), (0x2FF0, 0x2FFF)]
for v in ('86', '98'):
    copy = Path(tempfile.mkdtemp(), 'wubi-haifeng%s.db' % v)       # 用副本，不碰系统里的码表
    shutil.copy('%s/wubi-haifeng%s.db' % (sys.argv[1], v), copy)
    db = tabsqlitedb.TabSqliteDb(filename=str(copy), user_db=':memory:')
    mode = db.get_chinese_mode()
    if mode != 4:
        sys.exit('wubi-haifeng%s：ibus-table 取到的默认简繁模式是 %s，应为 4（显示全部字符）' % (v, mode))
    db.user_can_define_phrase = False
    groups, part = {}, None
    for line in Path(sys.argv[2], 'wubi-haifeng%s.txt' % v).read_text(encoding='utf-8').split('\n'):
        if line in ('BEGIN_TABLE', 'END_TABLE'):
            part = line
        elif part == 'BEGIN_TABLE' and line:
            groups.setdefault(line.split('\t')[0], []).append(line.split('\t')[1])
    best = {}
    for code, words in groups.items():
        for i, w in enumerate(words):
            if not any(a <= ord(x) <= b for x in w for a, b in HAN) and (w not in best or i < best[w][1]):   # 单个符号或符号词组
                best[w] = (code, i)
    want = {}
    for w, (code, i) in best.items():
        want.setdefault(code, []).append(w)
    missing = []
    for code, ws in want.items():
        got = {r[1] for r in db.select_words(code, chinese_mode=mode)}
        missing += [w for w in ws if w not in got]
    if missing:
        sys.exit('wubi-haifeng%s：%d 个符号在 ibus-table 里打不出，例如 %s' % (v, len(missing), ' '.join(missing[:20])))
    n = sum(1 for w in best if len(w) > 1)
    print('  ✓ wubi-haifeng%s：ibus-table 默认显示全部字符（模式 4）；%d 个符号%s都能从某个编码的候选里选出' % (v, len(best) - n, '和 %d 个符号词组' % n if n else ''))
PY
}

expect_fcitx5_content() {  # 用本机的 libime 读出码表，与源文件比对：每个编码下的候选及先后都一致
  [ -d $DIST ] || python3 "$ROOT/tools/hfwb.py" build --out $DIST >/dev/null
  for v in 86 98; do
    libime_tabledict -d $F/table/wubi-haifeng$v.main.dict /tmp/dump$v.txt || fail "本机的 libime 读不出 wubi-haifeng$v.main.dict"
  done
  python3 - "$DIST/linux/fcitx5" <<'PY'
import sys
from collections import defaultdict
from pathlib import Path
def groups(text):
    lines = text.split('\n')
    d = defaultdict(list)
    for x in lines[lines.index('[Data]') + 1:]:
        if x:
            c, w = x.split(' ', 1)
            d[c].append(w)
    return d
for v in ('86', '98'):
    got = groups(Path('/tmp/dump%s.txt' % v).read_text(encoding='utf-8'))
    want = groups(Path(sys.argv[1], 'wubi-haifeng%s.txt' % v).read_text(encoding='utf-8'))
    if got != want:
        bad = next(c for c in sorted(set(got) | set(want)) if got.get(c) != want.get(c))
        sys.exit('wubi-haifeng%s.main.dict 读出后与源文件不一致，编码 %s：%s ≠ %s' % (v, bad, got.get(bad), want.get(bad)))
    print('  ✓ 本机的 libime 读出 wubi-haifeng%s.main.dict，%d 个编码下的候选及先后与源文件一致' % (v, len(got)))
PY
}

expect_fcitx5_order() {  # Fcitx5 自带的词频（系统语言模型）要关着，不然它会重排同码候选
  local v
  for v in 86 98; do
    grep -qx 'UseSystemLanguageModel=False' $F/inputmethod/wubi-haifeng$v.conf || fail "$v 版没有关掉系统语言模型"
  done
  ok "系统语言模型关着，同码候选按码表的次序出"
}

ibus_files() { for v in 86 98; do echo "$T/wubi-haifeng$v.db $I/wubi-haifeng$v.svg $M/ibus-table-chinese-wubi-haifeng$v.appdata.xml"; done; }

verify() {  # dpkg --verify，略去容器镜像有意不装的文档（Ubuntu 镜像的 dpkg path-exclude）
  dpkg --verify "$1" | grep -v ' /usr/share/doc/' || true
}
deb_checks_installed() {  # 本项目的 deb 装着时，diversion 与校验
  local n
  n=$(dpkg-divert --list | grep -c "by $OURS" || true)
  [ "$n" = 6 ] || fail "应有 6 条 diversion，实有 $n 条"
  ok "dpkg-divert 登记了 6 个文件"
  [ -z "$(verify $OURS)" ] || fail "dpkg --verify $OURS 有问题：$(verify $OURS)"
  ok "dpkg --verify $OURS 无误"
}
distro_owned_haifeng_files() { dpkg -L $DISTRO 2>/dev/null | grep -E 'wubi-haifeng(86|98)\.(db|svg|appdata\.xml)$' || true; }

user_data() {  # 用本机 ibus-table 自己的代码，在一个临时的用户目录里：make 造一个词、调一次频、打几个码；check 核对升级后都还在
  python3 - "$1" "$T/wubi-haifeng86.db" "$DIST/linux/ibus/wubi-haifeng86.txt" <<'PY'
import os, shutil, sys, tempfile
from pathlib import Path
act, system, source = sys.argv[1:]
home = Path('/tmp/hfwb-user'); home.mkdir(exist_ok=True)
os.environ['XDG_DATA_HOME'] = os.environ['XDG_CACHE_HOME'] = str(home)
sys.path.insert(0, '/usr/share/ibus-table/engine')
import tabsqlitedb
copy = Path(tempfile.mkdtemp(), 'wubi-haifeng86.db')       # 用副本，不碰系统里的码表
shutil.copy(system, copy)
db = tabsqlitedb.TabSqliteDb(filename=str(copy), user_db='wubi-haifeng86-user.db')
WORD, PICK = ('hfwb', '海峰五笔的自造词'), ('wwww', '偷偷')       # 自造的词；调过频的词（共 5 次）
CODES = ('gglk', 'ymdg', 'aaaa')                             # 只打过、没有调频的码
if act == 'make':
    db.add_phrase(tabkeys=WORD[0], phrase=WORD[1], freq=-1, user_freq=1, database='user_db')
    db.add_phrase(tabkeys=PICK[0], phrase=PICK[1], freq=0, user_freq=5, database='user_db')
    for code in CODES + (WORD[0], PICK[0]):
        db.select_words(code)                                # 打过的码，ibus-table 记在用户目录的缓存里
    db.sync_usrdb()
    print('  升级前 gglk：%s' % ' '.join(r[1] for r in db.select_words('gglk')[:5]))
    sys.exit()
def rows(code):
    return [(r[1], r[3]) for r in db.select_words(code) if r[0] == code]
if WORD[1] not in [w for w, _ in rows(WORD[0])]:
    sys.exit('升级后自造词没有了：%s' % rows(WORD[0])[:10])
if dict(rows(PICK[0])).get(PICK[1]) != 5:
    sys.exit('升级后调频记录没有了：%s' % rows(PICK[0])[:10])
want, part = {}, None
for line in Path(source).read_text(encoding='utf-8').split('\n'):
    if line in ('BEGIN_TABLE', 'END_TABLE'):
        part = line
    elif part == 'BEGIN_TABLE' and line:
        want.setdefault(line.split('\t')[0], []).append(line.split('\t')[1])
for code in CODES:
    got = [w for w, _ in rows(code)]
    if got != want[code][:len(got)] or not got:
        sys.exit('升级后 %s 出的不是新次序：%s，应为 %s' % (code, got[:6], want[code][:6]))
print('  ✓ 自造词、调频记录都还在；%s 出的是新版的次序（gglk：%s）' % ('、'.join(CODES), ' '.join(want['gglk'][:5])))
PY
}

upgrade_from_release() {  # $1 = 包名；装上最新的正式版，再升级到这一次编的。没有取到正式版的包就返回 1
  [ -n "$OLD" ] && [ -f "$OLD/$1.$EXT" ] || { echo; echo "（没有最新正式版的 $1，不测升级）"; return 1; }
  step "7. 从最新的正式版升级：$1"
  pm install "$OLD/$1.$EXT"
  echo "  先装的正式版：$(pkg_version "$1")"
}
pkg_version() { if [ $PM = apt ]; then dpkg-query -W -f='${Version}' "$1"; else rpm -q --qf '%{VERSION}' "$1"; fi; }

# ---------------------------------------------------------------- IBus
test_ibus() {
  local pkg="$PKGS/$OURS.$EXT" jsum v
  pm install python3
  if pm has $DISTRO; then
    step "1. 装发行版自带的海峰五笔（$DISTRO）"
    pm install $DISTRO $JIDIAN
    DV=$(distro_versions)
    echo "  $DISTRO $(pkg_version $DISTRO)，带的是：$DV"
    expect_distro $(dbs)
    jsum=$(sha256sum $T/wubi-jidian86.db)
    expect_engines $(distro_engines)

    step "2. 装本项目的 $OURS"
    pm install "$pkg"
    expect_ours $T/wubi-haifeng86.db $T/wubi-haifeng98.db
    expect_our_icons
    expect_our_engines
    expect_ibus_content
    expect_ibus_engine_view
    [ "$(sha256sum $T/wubi-jidian86.db)" = "$jsum" ] || fail "极点五笔的码表被改动了"
    ok "极点五笔的码表原封未动"
    if [ $PM = apt ]; then
      expect_distro $(dbs | sed 's/$/.distrib/')
      for f in $(distro_owned_haifeng_files); do [ -f "$f.distrib" ] || fail "发行版的 $f 没有挪到 $f.distrib"; done
      ok "发行版的海峰五笔文件已改名挪开：$(distro_owned_haifeng_files | sed 's#.*/##; s#$#.distrib#' | tr '\n' ' ')"
      deb_checks_installed
      [ -z "$(verify $DISTRO)" ] || fail "dpkg --verify $DISTRO 有问题：$(verify $DISTRO)"
      ok "dpkg --verify $DISTRO 无误（发行版的文件完好，只是换了位置）"
      pm reinstall "$pkg"
      deb_checks_installed
      expect_ours $T/wubi-haifeng86.db
      ok "本项目的包重装（升级）后一切照旧"
    else
      ! pm installed $DISTRO || fail "$DISTRO 应已被本项目的包换下"
      ok "$DISTRO 已被换下"
      pm installed $JIDIAN || fail "$JIDIAN 不应受影响"
      rpm -V $OURS || fail "rpm -V $OURS 有问题"
      rpm -V $JIDIAN || fail "rpm -V $JIDIAN 有问题"
      ok "rpm -V 校验 $OURS、$JIDIAN 无误"
    fi

    step "3. 发行版的包重装、系统升级（dnf 另做 distro-sync）"
    [ $PM != apt ] || pm reinstall $DISTRO
    pm upgrade
    expect_ours $T/wubi-haifeng86.db $T/wubi-haifeng98.db
    expect_our_icons
    [ $PM != apt ] || expect_distro $(dbs | sed 's/$/.distrib/')
    [ $PM = apt ] || ! pm installed $DISTRO || fail "升级后 $DISTRO 又装回来了"
    expect_our_engines

    step "4. 卸载本项目的包，发行版自带的应复原"
    pm remove $OURS
    if [ $PM = apt ]; then
      expect_distro $(dbs)
      for v in 86 98; do
        case " $DV " in *" $v "*) ;; *) expect_gone $T/wubi-haifeng$v.db $I/wubi-haifeng$v.svg ;; esac
      done
      expect_gone $(ibus_files | tr ' ' '\n' | sed 's/$/.distrib/')
      [ -z "$(dpkg-divert --list | grep "by $OURS" || true)" ] || fail "diversion 没有撤销"
      ok "diversion 全部撤销"
      [ -z "$(verify $DISTRO)" ] || fail "dpkg --verify $DISTRO 有问题：$(verify $DISTRO)"
      ok "dpkg --verify $DISTRO 无误"
    else
      expect_gone $T/wubi-haifeng86.db $T/wubi-haifeng98.db
      pm install $DISTRO
      expect_distro $(dbs)
      ok "可以照常装回发行版的 $DISTRO"
    fi
    [ "$(sha256sum $T/wubi-jidian86.db)" = "$jsum" ] || fail "极点五笔的码表被改动了"
    ok "极点五笔的码表原封未动"
    expect_engines $(distro_engines)

    step "5. 反过来：先装本项目的包，再装发行版的包"
    pm remove $DISTRO
    pm install "$pkg"
    expect_ours $T/wubi-haifeng86.db $T/wubi-haifeng98.db
    [ $PM != apt ] || expect_gone $(dbs | sed 's/$/.distrib/')
    if [ $PM = apt ]; then
      pm install $DISTRO
      expect_ours $T/wubi-haifeng86.db $T/wubi-haifeng98.db
      expect_distro $(dbs | sed 's/$/.distrib/')
      ok "后装的发行版自带的海峰五笔自动落在 .distrib，不覆盖本项目的码表"
      pm remove $DISTRO
      expect_ours $T/wubi-haifeng86.db $T/wubi-haifeng98.db
      expect_gone $(dbs | sed 's/$/.distrib/')
    elif [ $PM = dnf ]; then
      pm install $DISTRO || true
      expect_ours $T/wubi-haifeng86.db $T/wubi-haifeng98.db
      ! pm installed $DISTRO || fail "$DISTRO 不应与本项目的包同时装上"
      ok "本项目的包装着时，再点名安装发行版的那个包，dnf 视为已装，不做改动"
    else
      # zypper 遇到用户点名安装被取代的包，会按用户的意思换回去；记下结果备查，再恢复本项目的包
      pm install $DISTRO >/dev/null 2>&1 || true
      echo "  点名安装 $DISTRO 之后：$(rpm -q $DISTRO $OURS 2>&1 | tr '\n' ' ')"
      ! pm installed $DISTRO || pm remove $DISTRO
      pm installed $OURS || pm install "$pkg"
      expect_ours $T/wubi-haifeng86.db $T/wubi-haifeng98.db
    fi
    expect_our_engines
  else
    step "发行版里没有海峰五笔，只测本项目的包"
    pm install "$pkg"
    expect_ours $T/wubi-haifeng86.db $T/wubi-haifeng98.db
    expect_our_icons
    expect_our_engines
    expect_ibus_content
    expect_ibus_engine_view
    [ $PM != apt ] || deb_checks_installed
  fi

  step "6. 全部卸载"
  pm remove $OURS
  expect_gone $(ibus_files) $(ibus_files | tr ' ' '\n' | sed 's/$/.distrib/')
  [ $PM != apt ] || [ -z "$(dpkg-divert --list | grep "by $OURS" || true)" ] || fail "diversion 没有撤销"
  expect_engines

  if upgrade_from_release $OURS; then
    user_data make
    pm install "$pkg"
    [ "$(pkg_version $OURS)" = "$(head -n1 "$ROOT/VERSION")" ] || fail "升级后的版本是 $(pkg_version $OURS)"
    ok "已升级到 $(pkg_version $OURS)"
    expect_ours $T/wubi-haifeng86.db $T/wubi-haifeng98.db
    expect_ibus_content
    user_data check
    pm remove $OURS
    expect_gone $(ibus_files)
  fi
}

# ---------------------------------------------------------------- Fcitx5
test_fcitx5() {
  step "Fcitx5：装本项目的 $OURS_FCITX"
  pm install python3 "$PKGS/$OURS_FCITX.$EXT"
  for v in 86 98; do
    for f in $F/table/wubi-haifeng$v.main.dict $F/inputmethod/wubi-haifeng$v.conf \
             /usr/share/icons/hicolor/scalable/apps/fcitx-wubi-haifeng$v.svg /usr/share/icons/hicolor/24x24/apps/fcitx-wubi-haifeng$v.png; do
      [ -f "$f" ] || fail "缺少 $f"
    done
  done
  grep -qx 'Name\[zh_CN\]=海峰五笔86' $F/inputmethod/wubi-haifeng86.conf || fail "86 版的名称不对"
  grep -qx 'Icon=fcitx-wubi-haifeng98' $F/inputmethod/wubi-haifeng98.conf || fail "98 版的图标名不对"
  expect_fcitx5_order
  [ ! -e /usr/share/fcitx5/inputmethod/wubi-haifeng98.conf ] || fail "/usr/share/fcitx5 下不应有本项目的文件，会与发行版的撞上"
  ok "码表、输入法配置、图标齐全，与发行版的目录分开"
  if ! command -v libime_tabledict >/dev/null; then
    case $PM in
      apt) pm install libime-bin ;;
      *) pm install /usr/bin/libime_tabledict 2>/dev/null || true ;;
    esac
  fi
  if command -v libime_tabledict >/dev/null; then
    expect_fcitx5_content
  else
    echo "  （这个发行版没有 libime_tabledict，跳过读出比对）"
  fi
  pm remove $OURS_FCITX
  expect_gone $F/table/wubi-haifeng86.main.dict $F/inputmethod/wubi-haifeng98.conf

  if upgrade_from_release $OURS_FCITX; then
    pm install "$PKGS/$OURS_FCITX.$EXT"
    [ "$(pkg_version $OURS_FCITX | sed 's/-[0-9]*$//')" = "$(head -n1 "$ROOT/VERSION")" ] || fail "升级后的版本是 $(pkg_version $OURS_FCITX)"   # deb 的打包号大于 1 时写在版本后面
    ok "已升级到 $(pkg_version $OURS_FCITX)"
    expect_fcitx5_order
    if command -v libime_tabledict >/dev/null; then expect_fcitx5_content; fi
    expect_gone /usr/share/fcitx5/table/wubi-haifeng98.main.dict /usr/share/fcitx5/inputmethod/wubi-haifeng98.conf
    pm remove $OURS_FCITX
    expect_gone $F/table $F/inputmethod
  fi
}

for i in 1 2 3 4 5; do      # 滚动发行版的镜像站正在更新时，软件源会一时取不全
  pm refresh && break
  [ $i -lt 5 ] || fail "软件源取不到"
  echo "（软件源没有取成，过一分钟再试）"
  sleep 60
done
case $WHICH in
  ibus) test_ibus ;;
  fcitx5) test_fcitx5 ;;
  *) test_ibus; test_fcitx5 ;;
esac
echo
echo "== 全部通过：$PRETTY_NAME"
