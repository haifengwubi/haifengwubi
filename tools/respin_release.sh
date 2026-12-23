#!/usr/bin/env bash
# 版本不变，换掉发布页上这一版的安装包和 SHA256SUMS.txt，再按 CHANGELOG 更新说明。标签和别的文件不动。
# 由“换 Fcitx5 安装包”“换 Windows 安装包”“换 macOS 安装包”三个流程调用，用到 gh（要有写发布页的权限）、dpkg、python3。
# 用法：tools/respin_release.sh fcitx5|windows|macos 新安装包所在的目录
set -euo pipefail
case "$1" in
  # 打包号看第一个文件；NAME 是 CHANGELOG 里的叫法
  fcitx5)  NAME='Fcitx5 安装包'; FILES=(fcitx5-table-wubi-haifeng.deb fcitx5-table-wubi-haifeng.rpm) ;;
  windows) NAME='Windows 安装包'; FILES=(HaifengWubi-Setup.exe) ;;
  macos)   NAME='macOS 安装包'; FILES=(HaifengWubi-macOS.zip) ;;
  *) echo "用法：$0 fcitx5|windows|macos 新安装包所在的目录" >&2; exit 2 ;;
esac
NEW="$(cd "$2" && pwd)"
cd "$(dirname "$0")/.."
VERSION="$(head -n1 VERSION)"
TAG="v$VERSION"
T="$(mktemp -d)"
mkdir "$T/old" "$T/new"

# 安装包的版本，写成“版本-打包号”，没有重打过的打包号是 0。Windows 安装程序的打包号是文件版本的第四位，macOS 程序的接在构建号后面
package_version() {
  case "$1" in
    *.deb) dpkg-deb -f "$1" Version ;;
    *.exe) python3 - "$1" <<'PY'
import struct, sys
data = open(sys.argv[1], 'rb').read()
at = data.index(struct.pack('<II', 0xFEEF04BD, 0x00010000))     # 版本资源 VS_FIXEDFILEINFO 的开头
high, low = struct.unpack_from('<II', data, at + 8)
print('%d.%d.%d-%d' % (high >> 16, high & 0xFFFF, low >> 16, low & 0xFFFF))
PY
    ;;
    *.zip) python3 - "$1" <<'PY'
import plistlib, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    info = plistlib.loads(z.read('HaifengWubi.app/Contents/Info.plist'))
print('%s-%s' % (info['CFBundleShortVersionString'], (info['CFBundleVersion'].split('.') + ['0'])[1]))
PY
    ;;
  esac
}

for f in "${FILES[@]}"; do gh release download "$TAG" -D "$T/old" -p "$f"; done
gh release download "$TAG" -D "$T/old" -p SHA256SUMS.txt
(cd "$T/old" && sha256sum --quiet --strict --ignore-missing -c SHA256SUMS.txt)

# 打包号要比发布页上的大，版本要相同
was="$(package_version "$T/old/${FILES[0]}")"
now="$(package_version "$NEW/${FILES[0]}")"
[ "${now%-*}" = "$VERSION" ] || { echo "新包的版本是 $now，应为 $VERSION" >&2; exit 1; }
dpkg --compare-versions "$now" gt "$was" || { echo "发布页上已经是 $was，新包是 $now，不用换" >&2; exit 1; }

# 校验清单只换这几行
for f in "${FILES[@]}"; do cp "$NEW/$f" "$T/new/"; done
while read -r sum name; do
  if [ -f "$T/new/$name" ]; then sum="$(sha256sum "$T/new/$name" | cut -d' ' -f1)"; fi
  printf '%s  %s\n' "$sum" "$name"
done < "$T/old/SHA256SUMS.txt" > "$T/new/SHA256SUMS.txt"
(cd "$T/new" && sha256sum --strict --ignore-missing -c SHA256SUMS.txt)
[ "$(diff "$T/old/SHA256SUMS.txt" "$T/new/SHA256SUMS.txt" | grep -c '^>')" = "${#FILES[@]}" ] \
  || { echo "校验清单应当只变 ${#FILES[@]} 行" >&2; exit 1; }

# 说明取自 CHANGELOG 的这一节，与“发布”流程相同
python3 - "$VERSION" > "$T/notes.md" <<'PY'
import re, sys
text = open('CHANGELOG.md', encoding='utf-8').read()
m = re.search(r'^## ' + re.escape(sys.argv[1]) + r'\b.*?$(.*?)(?=^## |\Z)', text, re.S | re.M)
print(m.group(1).strip())
print('\n各文件的 SHA-256 校验值见 SHA256SUMS.txt。Windows 安装程序的代码签名，见 [Code signing policy](https://github.com/haifengwubi/haifengwubi/blob/main/CODE_SIGNING_POLICY.md)。')
PY
grep "$NAME" "$T/notes.md" | grep -qF "$now" || { echo "CHANGELOG 里还没有写$NAME $now 换了什么" >&2; exit 1; }

for f in "${FILES[@]}" SHA256SUMS.txt; do gh release upload "$TAG" "$T/new/$f" --clobber; done
gh release edit "$TAG" --notes-file "$T/notes.md"
echo "$TAG 的$NAME：$was 换成 $now"
