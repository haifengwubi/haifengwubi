#!/usr/bin/env bash
# 生成 Linux 安装包：haifengwubi-ibus 与 haifengwubi-fcitx5，各出 deb 和 rpm。
# 依赖：python3、ibus-table（ibus-table-createdb）、libime-bin（libime_tabledict）、
#       dpkg-deb；出 rpm 还需要 rpm（rpmbuild）。
# 产物放在 build/release/，文件名不带版本号，主页的“最新版”链接因此可以固定不变。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
VERSION="$(head -n1 VERSION)"
B="$ROOT/build"
OUT="$B/release"
MAINT="SUN Haifeng <okuc@163.com>"
HOME_URL="https://haifengwubi.github.io"

rm -rf "$B"
mkdir -p "$OUT" "$B/ibus" "$B/fcitx5"
python3 tools/hfwb.py check --out "$ROOT/dist"

# ---- 编译码表
for v in 86 98; do
  ibus-table-createdb -n "$B/ibus/haifengwubi$v.db" -s "dist/linux/ibus/haifengwubi$v.txt"
  libime_tabledict "dist/linux/fcitx5/haifengwubi$v.txt" "$B/fcitx5/haifengwubi$v.main.dict"
done

# ---- 安装目录树
stage() {  # $1 = 包名
  local root="$B/root-$1"
  mkdir -p "$root/usr/share/doc/$1"
  cp LICENSE "$root/usr/share/doc/$1/copyright"
  cp README.md CHANGELOG.md "$root/usr/share/doc/$1/"
  echo "$root"
}
R_IBUS="$(stage haifengwubi-ibus)"
install -Dm644 "$B/ibus/haifengwubi86.db" "$R_IBUS/usr/share/ibus-table/tables/haifengwubi86.db"
install -Dm644 "$B/ibus/haifengwubi98.db" "$R_IBUS/usr/share/ibus-table/tables/haifengwubi98.db"
install -Dm644 icons/haifengwubi86.svg "$R_IBUS/usr/share/ibus-table/icons/haifengwubi86.svg"
install -Dm644 icons/haifengwubi98.svg "$R_IBUS/usr/share/ibus-table/icons/haifengwubi98.svg"

R_FCITX="$(stage haifengwubi-fcitx5)"
for v in 86 98; do
  install -Dm644 "$B/fcitx5/haifengwubi$v.main.dict" "$R_FCITX/usr/share/fcitx5/table/haifengwubi$v.main.dict"
  install -Dm644 "dist/linux/fcitx5/haifengwubi$v.conf" "$R_FCITX/usr/share/fcitx5/inputmethod/haifengwubi$v.conf"
  install -Dm644 "icons/haifengwubi$v.svg" "$R_FCITX/usr/share/icons/hicolor/scalable/apps/fcitx-haifengwubi$v.svg"
done

# ---- deb
deb() {  # $1 包名 $2 依赖 $3 说明
  local root="$B/root-$1" work="$B/deb-$1"
  rm -rf "$work"; cp -a "$root" "$work"; mkdir -p "$work/DEBIAN"
  cat > "$work/DEBIAN/control" <<EOF
Package: $1
Version: $VERSION
Architecture: all
Maintainer: $MAINT
Depends: $2
Section: utils
Priority: optional
Homepage: $HOME_URL
Installed-Size: $(du -ks "$root" | cut -f1)
Description: $3
 Haifeng Wubi v10: 86 and 98 code tables with the full Unicode Han
 repertoire and a mid-size lexicon.
 海峰五笔 v10：86、98 两版码表，收全 Unicode 汉字，配中档词库。
EOF
  dpkg-deb --root-owner-group --build "$work" "$OUT/$1.deb" >/dev/null
}
deb haifengwubi-ibus "ibus-table" "Haifeng Wubi v10 (86 and 98) tables for IBus"
deb haifengwubi-fcitx5 "fcitx5-table" "Haifeng Wubi v10 (86 and 98) tables for Fcitx5"

# ---- rpm
rpm_pkg() {  # $1 包名 $2 依赖 $3 说明
  local root="$B/root-$1" top="$B/rpm-$1"
  mkdir -p "$top"/{SPECS,RPMS,BUILD,BUILDROOT}
  local files
  files="$(cd "$root" && find . -type f | sed 's#^\.##' | sort)"
  cat > "$top/SPECS/$1.spec" <<EOF
Name: $1
Version: $VERSION
Release: 1
Summary: $3
License: 0BSD
URL: $HOME_URL
BuildArch: noarch
Requires: $2
%description
Haifeng Wubi v10: 86 and 98 code tables with the full Unicode Han repertoire
and a mid-size lexicon.
%install
mkdir -p %{buildroot}
cp -a $root/. %{buildroot}/
%files
$files
EOF
  rpmbuild -bb --quiet --define "_topdir $top" "$top/SPECS/$1.spec"
  cp "$top"/RPMS/noarch/*.rpm "$OUT/$1.rpm"
}
if command -v rpmbuild >/dev/null; then
  rpm_pkg haifengwubi-ibus "ibus-table" "Haifeng Wubi v10 (86 and 98) tables for IBus"
  rpm_pkg haifengwubi-fcitx5 "fcitx5-chinese-addons" "Haifeng Wubi v10 (86 and 98) tables for Fcitx5"
else
  echo "未找到 rpmbuild，跳过 rpm 包" >&2
fi

# ---- macOS 轻量版与码表源文件
cp dist/macos/haifengwubi86.inputplugin dist/macos/haifengwubi98.inputplugin "$OUT/"
cp dist/macos/haifengwubi86.cin dist/macos/haifengwubi98.cin "$OUT/"
(cd "$ROOT" && zip -q -r "$OUT/haifengwubi-tables.zip" tables LICENSE README.md CHANGELOG.md VERSION)

(cd "$OUT" && sha256sum * > SHA256SUMS.txt)
echo "海峰五笔 $VERSION 安装包："
ls -l "$OUT"
