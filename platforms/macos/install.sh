#!/bin/bash
# 海峰五笔 macOS 安装脚本
#
# 用法（在“终端”里运行）：
#   curl -fsSL https://okuc.net/haifengwubi/mac.sh | bash
#
# 先从 okuc.net 下载最新版，下不到再从 GitHub 下载；核对 SHA-256 无误后，
# 装到 ~/Library/Input Methods，并启用“海峰五笔”输入法。
# 用终端下载的文件不带“来自互联网”的标记，所以不会弹出“无法验证”的提示。
set -euo pipefail

file=HaifengWubi-macOS.zip
dest="$HOME/Library/Input Methods"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 从一处下载安装包和校验清单，校验值相符才算成功
fetch() {
  curl -fL --connect-timeout 10 --retry 2 --progress-bar -o "$tmp/$file" "$1/$file" || return 1
  curl -fsSL --connect-timeout 10 --retry 2 -o "$tmp/SHA256SUMS.txt" "$1/SHA256SUMS.txt" || return 1
  want=$(awk -v f="$file" '$2 == f {print $1}' "$tmp/SHA256SUMS.txt")
  got=$(shasum -a 256 "$tmp/$file" | awk '{print $1}')
  [ -n "$want" ] && [ "$want" = "$got" ]
}

echo "正在下载海峰五笔……"
if [ -n "${HFWB_URL:-}" ]; then
  curl -fL --progress-bar -o "$tmp/$file" "$HFWB_URL"
elif fetch https://okuc.net/haifengwubi/download; then
  :
elif echo "改从 GitHub 下载……" && fetch https://github.com/haifengwubi/haifengwubi/releases/latest/download; then
  :
else
  echo "下载失败，或文件校验不符。请稍后重试，或到主页手动下载。" >&2
  exit 1
fi
ditto -x -k "$tmp/$file" "$tmp"
if [ ! -d "$tmp/HaifengWubi.app" ]; then
  echo "下载的文件不完整，请重试。" >&2
  exit 1
fi

mkdir -p "$dest"
pkill -x HaifengWubi 2>/dev/null || true
rm -rf "$dest/HaifengWubi.app"
mv "$tmp/HaifengWubi.app" "$dest/"
xattr -dr com.apple.quarantine "$dest/HaifengWubi.app" 2>/dev/null || true
"$dest/HaifengWubi.app/Contents/MacOS/HaifengWubi" --install
