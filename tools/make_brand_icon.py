#!/usr/bin/env python3
"""生成海峰五笔的方形图标 icons/haifengwubi.svg（主页用）和 macOS 程序包的图标 HaifengWubi.icns。

标志字形是直角 S 中间插一条略斜的竖线（见 tools/shf_glyph.py）：S、小写 h、f 暗含孙海峰 Shf，
乍看又像“五”字。
- icons/haifengwubi.svg：黑色圆角方块，白色标志字形（字高为方块边长的一半，笔画较粗），主页的图标和标题栏用。
- platforms/macos/imk/Resources/HaifengWubi.icns：Finder 里双击安装时看到的图标。与 Windows 的 hf.ico
  同一画法（字约占底块 65%，笔画与系统“五”同样粗，见 tools/brand_raster.py），字用纯白；按 macOS 图标的版式四周各留约 10%。
macOS 菜单栏的模板图另由 tools/make_mac_icons.py 生成，Windows 的图标由 tools/make_win_icons.py 生成。
Linux 的两个码表用同一画法、不同底色的图标（86 深蓝、98 深红），由 tools/make_linux_icons.py 生成。

用法：python3 tools/make_brand_icon.py
依赖：pip install shapely pillow cairocffi numpy
"""
from pathlib import Path

from shapely.geometry import box

import shf_glyph

ROOT = Path(__file__).resolve().parent.parent
SIZE = 48.0          # 画布 48×48
RADIUS = 10.0        # 圆角
GLYPH = 24.0         # 字形高度
COLOR_PLATE = '#222222'
COLOR_TEXT = '#ffffff'


def path_data(shape):
    parts = []
    for poly in getattr(shape, 'geoms', [shape]):
        for ring in [poly.exterior] + list(poly.interiors):
            pts = list(ring.coords)[:-1]
            parts.append('M' + ' L'.join('%.2f %.2f' % p for p in pts) + ' Z')
    return ' '.join(parts)


def main():
    plate = box(RADIUS, RADIUS, SIZE - RADIUS, SIZE - RADIUS).buffer(RADIUS, quad_segs=24)
    glyphs = shf_glyph.centered(GLYPH, SIZE / 2, SIZE / 2)
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48" width="48" height="48">\n'
           '  <title>海峰五笔</title>\n'
           '  <path fill="%s" d="%s"/>\n'
           '  <path fill="%s" d="%s"/>\n'
           '</svg>\n') % (COLOR_PLATE, path_data(plate.simplify(0.02)), COLOR_TEXT, path_data(glyphs))
    out = ROOT / 'icons' / 'haifengwubi.svg'
    out.write_text(svg, encoding='utf-8')
    print(out, len(svg), '字节')

    import brand_raster
    # 每个尺寸单独画（16 pt@2x 即 32 像素起），底块占画布的 824/1024
    frames = [brand_raster.plate_icon(n, 0xFF, body=round(n * 824 / 1024)) for n in (1024, 512, 256, 128, 64, 32)]
    icns = ROOT / 'platforms' / 'macos' / 'imk' / 'Resources' / 'HaifengWubi.icns'
    frames[0].save(icns, format='ICNS', append_images=frames[1:])
    print(icns, icns.stat().st_size, '字节')


if __name__ == '__main__':
    main()
