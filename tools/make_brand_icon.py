#!/usr/bin/env python3
"""生成海峰五笔的方形图标和 macOS 程序包的图标。

标志字形是直角 S 中间插一条略斜的竖线（见 tools/shf_glyph.py）：S、小写 h、f 暗含孙海峰 Shf，
乍看又像“五”字。画法见 tools/brand_raster.py，底块左深蓝、右深红，字用纯白。
- icons/haifengwubi.svg：主页用的图标。
- icons/haifengwubi-mono.svg：同一画法的黑白图标，深灰底、白字，供只能用单色的地方用。
- platforms/macos/imk/Resources/HaifengWubi.icns：Finder 里和双击安装时看到的图标。
macOS 菜单栏的模板图另由 tools/make_mac_icons.py 生成，Windows 的图标由 tools/make_win_icons.py 生成，
Linux 两个码表的图标由 tools/make_linux_icons.py 生成，海峰笔画的图标由 tools/make_bihua_icons.py 生成。

用法：python3 tools/make_brand_icon.py
依赖：pip install shapely pillow cairocffi numpy
"""
from pathlib import Path

import brand_raster as R

ROOT = Path(__file__).resolve().parent.parent
PLATE = (R.BLUE, R.RED)


def main():
    for name, plate in (('haifengwubi', PLATE), ('haifengwubi-mono', R.GREY)):
        out = ROOT / 'icons' / (name + '.svg')
        out.write_text(R.plate_svg('海峰五笔', R.WHITE, plate), encoding='utf-8')
        print(out)
    icns = ROOT / 'platforms' / 'macos' / 'imk' / 'Resources' / 'HaifengWubi.icns'
    R.save_icns(icns, R.WHITE, PLATE)
    print(icns, icns.stat().st_size, '字节')


if __name__ == '__main__':
    main()
