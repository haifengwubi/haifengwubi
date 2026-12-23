#!/usr/bin/env bash
# 生成 Linux 安装包：ibus-table-wubi-haifeng（IBus）与 fcitx5-table-wubi-haifeng（Fcitx5），各出 deb 和 rpm。
#
# 输入法的标识与发行版 ibus-table-chinese 里的海峰五笔相同：wubi-haifeng86、wubi-haifeng98。
# IBus 码表的格式和编译方法与上游相同（见 tools/hfwb.py），所以本包与发行版的包是同一个输入法，
# 装上即接替发行版自带的那份，用户的自造词和设置照用：
#   deb（Debian、Ubuntu）：发行版的海峰五笔与极点五笔同在 ibus-table-wubi 包里，不能整包替换。本包安装时用 dpkg-divert
#        把发行版的海峰五笔文件改名挪开（加 .distrib 后缀），卸载时自动挪回；极点五笔不受影响，发行版的包照常升级。
#   rpm（Fedora、openSUSE）：发行版的海峰五笔单独成包 ibus-table-chinese-wubi-haifeng，本包声明取代它（Obsoletes/Provides），
#        安装时包管理器自动把它换下。
# Fcitx5 包的码表和配置放在 /usr/local/share/fcitx5，不放 /usr/share：发行版的 fcitx5-table-extra 也用 wubi-haifeng98 这个标识，
# 放在一处，两个包就撞文件。Fcitx5 先读 /usr/local/share，两个包都装着时用本包的这一份，清单里只出一个；卸载本包，接着用发行版的。
#
# 依赖：python3、ibus-table（ibus-table-createdb）、libime-bin（libime_tabledict）、dpkg-deb；出 rpm 还需要 rpm（rpmbuild）。
# Fcitx5 码表要用 libime 1.1.2 以前的 libime_tabledict 编：之后的版本写 zstd 压缩的新格式（版本 2），
# Debian 12、Ubuntu 22.04 等发行版的 libime 读不出；旧格式（版本 1）新旧 libime 都能读。环境变量 LIBIME_TABLEDICT
# 可以指定用哪个命令编，CI 里用 Ubuntu 22.04 容器里的（见 .github/workflows/ci.yml）。
# 产物放在 build/release/，文件名不带版本号，主页的“最新版”链接因此可以固定不变。
# 装好以后的实测见 tools/test_linux_packages.sh。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
VERSION="$(head -n1 VERSION)"
B="$ROOT/build"
OUT="$B/release"
MAINT="SUN Haifeng <okuc@163.com>"
HOME_URL="https://okuc.net/haifengwubi/"
IBUS_PKG=ibus-table-wubi-haifeng
FCITX_PKG=fcitx5-table-wubi-haifeng
# 打包号，平时是 1。版本不变、只重打 Fcitx5 包时加 1，写成“版本:打包号”；版本一换，自动回到 1
FCITX_RESPIN=10.0.1:3
FCITX_REL=1
[ "${FCITX_RESPIN%%:*}" != "$VERSION" ] || FCITX_REL="${FCITX_RESPIN##*:}"
DISTRO_RPM=ibus-table-chinese-wubi-haifeng     # Fedora、openSUSE 自带的海峰五笔
PNG_SIZES="16 22 24 32 48 64 128"
LIBIME_TABLEDICT="${LIBIME_TABLEDICT:-libime_tabledict}"

rm -rf "$B"
mkdir -p "$OUT" "$B/ibus" "$B/fcitx5"
python3 tools/hfwb.py check --out "$ROOT/dist"

# ---- 编译码表。IBus 与上游 ibus-table-chinese 的 CMake 做法相同：ibus-table-createdb -n 库 -s 源
for v in 86 98; do
  ibus-table-createdb -n "$B/ibus/wubi-haifeng$v.db" -s "dist/linux/ibus/wubi-haifeng$v.txt"
  $LIBIME_TABLEDICT "dist/linux/fcitx5/wubi-haifeng$v.txt" "$B/fcitx5/wubi-haifeng$v.main.dict"
  ver=$(od -An -tx1 -j4 -N4 "$B/fcitx5/wubi-haifeng$v.main.dict" | tr -d ' \n')
  if [ "$ver" != 00000001 ] && [ -z "${ALLOW_NEW_LIBIME_FORMAT:-}" ]; then
    echo "Fcitx5 码表是新格式（版本 $ver），Debian 12、Ubuntu 22.04 等的 libime 读不出。" >&2
    echo "请用 libime 1.1.2 以前的 libime_tabledict 编（设 LIBIME_TABLEDICT，见 .github/workflows/ci.yml）；只为本机试用可设 ALLOW_NEW_LIBIME_FORMAT=1。" >&2
    exit 1
  fi
done

# ---- 安装目录树
stage() {  # $1 = 包名
  local root="$B/root-$1"
  mkdir -p "$root/usr/share/doc/$1"
  cp LICENSE "$root/usr/share/doc/$1/copyright"
  cp README.md CHANGELOG.md "$root/usr/share/doc/$1/"
  echo "$root"
}
R_IBUS="$(stage $IBUS_PKG)"
DIVERT=""   # 与发行版的包同名、deb 里要改名挪开的文件
for v in 86 98; do
  for f in "/usr/share/ibus-table/tables/wubi-haifeng$v.db:$B/ibus/wubi-haifeng$v.db" \
           "/usr/share/ibus-table/icons/wubi-haifeng$v.svg:icons/wubi-haifeng$v.svg" \
           "/usr/share/metainfo/ibus-table-chinese-wubi-haifeng$v.appdata.xml:platforms/linux/metainfo/ibus-table-chinese-wubi-haifeng$v.appdata.xml"; do
    install -Dm644 "${f#*:}" "$R_IBUS${f%%:*}"
    DIVERT="$DIVERT ${f%%:*}"
  done
done

R_FCITX="$(stage $FCITX_PKG)"
for v in 86 98; do
  install -Dm644 "$B/fcitx5/wubi-haifeng$v.main.dict" "$R_FCITX/usr/local/share/fcitx5/table/wubi-haifeng$v.main.dict"
  install -Dm644 "dist/linux/fcitx5/wubi-haifeng$v.conf" "$R_FCITX/usr/local/share/fcitx5/inputmethod/wubi-haifeng$v.conf"
  install -Dm644 "icons/wubi-haifeng$v.svg" "$R_FCITX/usr/share/icons/hicolor/scalable/apps/fcitx-wubi-haifeng$v.svg"
  for n in $PNG_SIZES; do
    install -Dm644 "icons/linux/wubi-haifeng$v-$n.png" "$R_FCITX/usr/share/icons/hicolor/${n}x${n}/apps/fcitx-wubi-haifeng$v.png"
  done
done

DESC_IBUS="Haifeng Wubi 86 and 98 for IBus (ibus-table)"
DESC_FCITX="Haifeng Wubi 86 and 98 for Fcitx5"
LONG_IBUS=" Haifeng Wubi v10: 86 and 98 code tables covering more than 100,000
 Unicode Han characters, with a mid-size lexicon. These are the same input
 methods as wubi-haifeng86 and wubi-haifeng98 in ibus-table-chinese: this
 package takes the place of the distribution's Haifeng Wubi files. Other tables
 are not touched.
 海峰五笔 v10：86、98 两版码表，收 Unicode 汉字十万余个，配中词库。与发行版里的
 海峰五笔是同一个输入法，装上即接替发行版自带的；其他码表不受影响。"
LONG_FCITX=" Haifeng Wubi v10: 86 and 98 code tables covering more than 100,000
 Unicode Han characters, with a mid-size lexicon, for the Fcitx5 table engine.
 海峰五笔 v10：86、98 两版码表，收 Unicode 汉字十万余个，配中词库。"

# ---- deb
deb() {  # $1 包名 $2 依赖 $3 简介 $4 说明 $5 打包号
  local root="$B/root-$1" work="$B/deb-$1"
  rm -rf "$work"; cp -a "$root" "$work"; mkdir -p "$work/DEBIAN"
  cat > "$work/DEBIAN/control" <<EOF
Package: $1
Version: $VERSION$([ "${5:-1}" = 1 ] || echo "-$5")
Architecture: all
Maintainer: $MAINT
Depends: $2
Section: utils
Priority: optional
Homepage: $HOME_URL
Installed-Size: $(du -ks "$root" | cut -f1)
Description: $3
$4
EOF
  (cd "$work" && find usr -type f -print0 | sort -z | xargs -0 md5sum) > "$work/DEBIAN/md5sums"
  if [ "$1" = "$IBUS_PKG" ]; then
    cat > "$work/DEBIAN/preinst" <<EOF
#!/bin/sh
# 发行版的 ibus-table-wubi 里也有海峰五笔，与极点五笔同在一个包里。
# 把它的海峰五笔文件改名挪开（加 .distrib 后缀），本包卸载时再挪回；极点五笔不受影响。
set -e
if [ "\$1" = install ] || [ "\$1" = upgrade ]; then
    for f in$DIVERT; do
        dpkg-divert --quiet --package $1 --add --rename --divert "\$f.distrib" "\$f"
    done
fi
EOF
    cat > "$work/DEBIAN/postrm" <<EOF
#!/bin/sh
# 本包卸载后，把发行版的海峰五笔文件挪回原处。
set -e
case "\$1" in
    remove|abort-install|disappear)
        for f in$DIVERT; do
            dpkg-divert --quiet --package $1 --remove --rename --divert "\$f.distrib" "\$f"
        done
        ;;
esac
EOF
    chmod 755 "$work/DEBIAN/preinst" "$work/DEBIAN/postrm"
  fi
  dpkg-deb --root-owner-group --build "$work" "$OUT/$1.deb" >/dev/null
}
deb $IBUS_PKG "ibus-table (>= 1.16)" "$DESC_IBUS" "$LONG_IBUS"
deb $FCITX_PKG "fcitx5-table" "$DESC_FCITX" "$LONG_FCITX" $FCITX_REL

# ---- rpm
rpm_pkg() {  # $1 包名 $2 依赖及其他声明 $3 简介 $4 说明 $5 打包号
  local root="$B/root-$1" top="$B/rpm-$1"
  mkdir -p "$top"/{SPECS,RPMS,BUILD,BUILDROOT}
  local files
  files="%dir /usr/share/doc/$1
$(cd "$root" && find . -type d -path './usr/local/share/*' | sed 's#^\.#%dir #' | sort)
$(cd "$root" && find . -type f | sed 's#^\.##' | sort)"
  cat > "$top/SPECS/$1.spec" <<EOF
Name: $1
Version: $VERSION
Release: ${5:-1}
Summary: $3
License: BSD-3-Clause
URL: $HOME_URL
BuildArch: noarch
$2
%description
$(echo "$4" | sed 's/^ //')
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
  rpm_pkg $IBUS_PKG "Requires: ibus-table >= 1.16
# 发行版的海峰五笔单独成包，本包取而代之
Obsoletes: $DISTRO_RPM < 10
Provides: $DISTRO_RPM = %{version}-%{release}" "$DESC_IBUS" "$LONG_IBUS"
  rpm_pkg $FCITX_PKG "Requires: fcitx5-chinese-addons" "$DESC_FCITX" "$LONG_FCITX" $FCITX_REL
else
  echo "未找到 rpmbuild，跳过 rpm 包" >&2
fi

# ---- macOS 轻量版与码表源文件
cp dist/macos/haifengwubi86.inputplugin dist/macos/haifengwubi98.inputplugin "$OUT/"
cp dist/macos/haifengwubi86.cin dist/macos/haifengwubi98.cin "$OUT/"
(cd "$ROOT" && zip -q -r "$OUT/haifengwubi-tables.zip" tables LICENSE NOTICE.md README.md CHANGELOG.md SOURCES.md VERSION)

# ---- 全汉字笔画码表
# 文件名含汉字，用 Python 打包，压缩包里标明 UTF-8，各系统解压都不乱码
python3 - "$ROOT" "$OUT/quanhanzi-bihua.zip" <<'PY'
import os, sys, zipfile
root, out = sys.argv[1], sys.argv[2]
names = ['bihua/README.md', 'bihua/全汉字笔画码表.txt', 'bihua/全汉字笔画码表_简化版.txt', 'LICENSE']
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for name in names:
        z.write(os.path.join(root, name), name)
PY

(cd "$OUT" && sha256sum * > SHA256SUMS.txt)
echo "海峰五笔 $VERSION 安装包："
ls -l "$OUT"
