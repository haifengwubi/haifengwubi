#!/bin/bash
# 海峰五笔 macOS 安装脚本
#
# 用法（在“终端”里运行）：
#   curl -fsSL https://haifengwubi.github.io/mac.sh | bash
#
# 从 GitHub 下载最新版，装到 ~/Library/Input Methods，并启用“海峰五笔”（86、98 方案在设置里选）。
# 用终端下载的文件不带“来自互联网”的标记，所以不会弹出“无法验证”的提示。
set -euo pipefail

url="${HFWB_URL:-https://github.com/haifengwubi/haifengwubi/releases/latest/download/HaifengWubi-macOS.zip}"
dest="$HOME/Library/Input Methods"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "正在下载海峰五笔……"
curl -fL --progress-bar -o "$tmp/HaifengWubi-macOS.zip" "$url"
ditto -x -k "$tmp/HaifengWubi-macOS.zip" "$tmp"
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
