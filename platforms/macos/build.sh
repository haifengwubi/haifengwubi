#!/bin/bash
# 在 macOS 上编译海峰五笔输入法，生成 build/macos/HaifengWubi-macOS.zip。
# 需要 Xcode 命令行工具。没有苹果开发者证书，只做临时签名（ad hoc）。
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
src="$root/platforms/macos/imk"
out="$root/build/macos"
app="$out/HaifengWubi.app"
version=$(sed -n 1p "$root/VERSION")
build=$(sed -n 2p "$root/VERSION" | tr -d '-')
# 版本不变、只重打 macOS 安装包时，RESPIN 写成“版本:打包号”，打包号从 2 起；版本一换，自动作废（见 RELEASING.md）。
# 重打过的，版本显示成 10.0.1-2，构建号后面也接上打包号
package=$version
IFS=: read -r respin_version respin < "$root/platforms/macos/RESPIN"
if [ "$respin_version" = "$version" ]; then package=$version-$respin; build=$build.$respin; fi

rm -rf "$out"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

# 编译 Apple 芯片和 Intel 两套，合成通用二进制
for arch in arm64 x86_64; do
  xcrun swiftc -O -whole-module-optimization -module-name HaifengWubi \
    -target "$arch-apple-macos11.0" \
    -framework Cocoa -framework InputMethodKit -framework Carbon \
    -o "$out/HaifengWubi-$arch" "$src"/Sources/*.swift
done
lipo -create -output "$app/Contents/MacOS/HaifengWubi" "$out/HaifengWubi-arm64" "$out/HaifengWubi-x86_64"
rm "$out/HaifengWubi-arm64" "$out/HaifengWubi-x86_64"

sed -e "s/@VERSION@/$version/" -e "s/@BUILD@/$build/" -e "s/@PACKAGE@/$package/" "$src/Info.plist" > "$app/Contents/Info.plist"
printf 'APPL????' > "$app/Contents/PkgInfo"
cp -R "$src/Resources/." "$app/Contents/Resources/"
# 码表由 tools/hfwb.py 从主码表生成（三档词库合在一个文件里），生成时逐条还原核对
python3 "$root/tools/hfwb.py" check --out "$out/dist"
cp "$out/dist/macos/haifengwubi86.lex" "$out/dist/macos/haifengwubi98.lex" "$app/Contents/Resources/"
cp "$root/tables/extras/assoc.txt" "$root/tables/extras/tghz2013.txt" "$root/tables/extras/gbk.txt" "$app/Contents/Resources/"
cp "$root/LICENSE" "$app/Contents/Resources/LICENSE.txt"

plutil -lint "$app/Contents/Info.plist" "$app"/Contents/Resources/*.lproj/InfoPlist.strings
"$app/Contents/MacOS/HaifengWubi" --selftest

codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --verbose=2 "$app"

(cd "$out" && ditto -c -k --sequesterRsrc --keepParent HaifengWubi.app HaifengWubi-macOS.zip)
ls -l "$out"
