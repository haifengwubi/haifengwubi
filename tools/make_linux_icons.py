#!/usr/bin/env python3
"""生成 Linux 版两个码表的图标。

与 Windows 的 hf.ico 同一画法：底块占满图标，标志字形约占底块的 65%，笔画与系统“五”同样粗，字用浅灰白
（画法见 tools/brand_raster.py）；底块只用一种颜色：86 版深蓝，98 版深红。

- icons/wubi-haifeng86.svg、icons/wubi-haifeng98.svg：IBus 装到 /usr/share/ibus-table/icons/，
  Fcitx5 装到图标主题的 scalable 目录；笔画按 48 像素对齐整像素。
- icons/linux/wubi-haifeng{86,98}-{16,22,24,32,48,64,128}.png：各尺寸单独画、对齐整像素，
  装进 hicolor 图标主题，Fcitx5 托盘等处的小图标用。
文件名与发行版 ibus-table-chinese 里海峰五笔的图标相同（wubi-haifeng86.svg），装上后直接替换旧图标。

用法：python3 tools/make_linux_icons.py
依赖：pip install cairocffi shapely pillow numpy
"""
from pathlib import Path

import brand_raster as R

ROOT = Path(__file__).resolve().parent.parent
PLATES = {'86': R.BLUE, '98': R.RED}
PNG_SIZES = (16, 22, 24, 32, 48, 64, 128)


def main():
    (ROOT / 'icons' / 'linux').mkdir(parents=True, exist_ok=True)
    for v, plate in PLATES.items():
        out = ROOT / 'icons' / ('wubi-haifeng%s.svg' % v)
        out.write_text(R.plate_svg('海峰五笔' + v, R.INK, plate), encoding='utf-8')
        print(out)
        for n in PNG_SIZES:
            png = ROOT / 'icons' / 'linux' / ('wubi-haifeng%s-%d.png' % (v, n))
            R.plate_icon(n, R.INK, plate=plate).save(png)
        print(ROOT / 'icons' / 'linux', 'PNG', ', '.join(map(str, PNG_SIZES)))


if __name__ == '__main__':
    main()
