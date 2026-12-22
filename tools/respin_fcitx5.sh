#!/usr/bin/env bash
# 换掉发布页上这一版的 Fcitx5 安装包：deb、rpm、SHA256SUMS.txt 三个文件，再按 CHANGELOG 更新说明。标签和别的文件不动。
# 由 .github/workflows/respin-fcitx5.yml 调用，用到 gh（要有写发布页的权限）和 dpkg。
# 用法：tools/respin_fcitx5.sh 新安装包所在的目录
set -euo pipefail
NEW="$(cd "$1" && pwd)"
cd "$(dirname "$0")/.."
VERSION="$(head -n1 VERSION)"
TAG="v$VERSION"
PKG=fcitx5-table-wubi-haifeng
T="$(mktemp -d)"
mkdir "$T/old" "$T/new"

gh release download "$TAG" -D "$T/old" -p "$PKG.*" -p SHA256SUMS.txt
(cd "$T/old" && sha256sum --quiet --strict --ignore-missing -c SHA256SUMS.txt)

# 打包号要比发布页上的大，版本要相同
was="$(dpkg-deb -f "$T/old/$PKG.deb" Version)"
now="$(dpkg-deb -f "$NEW/$PKG.deb" Version)"
[ "${now%-*}" = "$VERSION" ] || { echo "新包的版本是 $now，应为 $VERSION" >&2; exit 1; }
dpkg --compare-versions "$now" gt "$was" || { echo "发布页上已经是 $was，新包是 $now，不用换" >&2; exit 1; }

# 校验清单只换这两行
cp "$NEW/$PKG.deb" "$NEW/$PKG.rpm" "$T/new/"
while read -r sum name; do
  if [ -f "$T/new/$name" ]; then sum="$(sha256sum "$T/new/$name" | cut -d' ' -f1)"; fi
  printf '%s  %s\n' "$sum" "$name"
done < "$T/old/SHA256SUMS.txt" > "$T/new/SHA256SUMS.txt"
(cd "$T/new" && sha256sum --strict --ignore-missing -c SHA256SUMS.txt)
[ "$(diff "$T/old/SHA256SUMS.txt" "$T/new/SHA256SUMS.txt" | grep -c '^>')" = 2 ] || { echo "校验清单应当只变两行" >&2; exit 1; }

# 说明取自 CHANGELOG 的这一节，与“发布”流程相同
python3 - "$VERSION" > "$T/notes.md" <<'PY'
import re, sys
text = open('CHANGELOG.md', encoding='utf-8').read()
m = re.search(r'^## ' + re.escape(sys.argv[1]) + r'\b.*?$(.*?)(?=^## |\Z)', text, re.S | re.M)
print(m.group(1).strip())
print('\n各文件的 SHA-256 校验值见 SHA256SUMS.txt。')
PY
grep -q "$now" "$T/notes.md" || { echo "CHANGELOG 里还没有写 $now 换了什么" >&2; exit 1; }

gh release upload "$TAG" "$T/new/$PKG.deb" "$T/new/$PKG.rpm" "$T/new/SHA256SUMS.txt" --clobber
gh release edit "$TAG" --notes-file "$T/notes.md"
echo "$TAG 的 Fcitx5 安装包：$was 换成 $now"
