#!/usr/bin/env python3
"""生成海峰笔画的图标，供海峰笔画仓库（haifengwubi/haifengbihua）和主页用。

标志与海峰五笔的相同，只是斜竖的上端出头。方形图标的画法见 tools/brand_raster.py，字用浅灰白；
macOS 菜单栏的模板图见 tools/make_mac_icons.py，出头 1.75 pt，字形下移 0.5 pt。
输出目录里各文件的位置与海峰笔画仓库相同：
- icons/stroke-haifeng5.svg、icons/stroke-haifeng10.svg，icons/linux/ 下的 PNG：Linux 两个码表的图标，
  简化码深绿，全息码紫；
- platforms/windows/tsf/image/hb.ico：Windows 的图标，左深绿、右紫；
- platforms/macos/imk/Resources/HaifengBihua.icns：macOS 程序包的图标，左深绿、右紫；
- platforms/macos/imk/Resources/hb.pdf：macOS 菜单栏的模板图；
- haifengbihua.svg：主页的图标，左深绿、右紫。

用法：python3 tools/make_bihua_icons.py 输出目录
依赖：pip install cairocffi shapely pillow numpy
"""
import sys
from pathlib import Path

import brand_raster as R
import make_linux_icons
import make_mac_icons

LINUX = {'stroke-haifeng5': ('海峰笔画', R.GREEN), 'stroke-haifeng10': ('海峰十画', R.PURPLE)}
PLATE = (R.GREEN, R.PURPLE)


def main():
    out = Path(sys.argv[1])
    linux, win, mac = out / 'icons' / 'linux', out / 'platforms/windows/tsf/image', out / 'platforms/macos/imk/Resources'
    for folder in (linux, win, mac):
        folder.mkdir(parents=True, exist_ok=True)
    for name, (title, plate) in LINUX.items():
        (out / 'icons' / (name + '.svg')).write_text(R.plate_svg(title, R.INK, plate, rise=True), encoding='utf-8')
        for n in make_linux_icons.PNG_SIZES:
            R.plate_icon(n, R.INK, plate=plate, rise=True).save(linux / ('%s-%d.png' % (name, n)))
    R.keyboard_ico(win / 'hb.ico', PLATE, rise=True)
    R.save_icns(mac / 'HaifengBihua.icns', R.INK, PLATE, rise=True)
    make_mac_icons.draw(mac / 'hb.pdf', rise=1.75, drop=0.5)
    (out / 'haifengbihua.svg').write_text(R.plate_svg('海峰笔画', R.INK, PLATE, rise=True), encoding='utf-8')


if __name__ == '__main__':
    main()
