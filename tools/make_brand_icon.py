#!/usr/bin/env python3
"""生成海峰五笔的方形图标 icons/haifengwubi.svg：黑色圆角方块，白色标志字形。

标志字形是直角 S 中间插一条略斜的竖线（见 tools/shf_glyph.py）：S、小写 h、f 暗含孙海峰 Shf，
乍看又像“五”字。macOS、Windows 输入法和主页都用这个图标；macOS 菜单栏的模板图另由
tools/make_mac_icons.py 生成（22×16 pt，与系统输入法图标同大）。Linux 的两个码表仍用
icons/haifengwubi86.svg、icons/haifengwubi98.svg 区分。

同时生成 macOS 程序包的图标 platforms/macos/imk/Resources/HaifengWubi.icns（Finder 里双击安装时看到的），
按 macOS 图标的版式四周各留约 10% 的空白。

用法：python3 tools/make_brand_icon.py
依赖：pip install cairosvg shapely pillow
"""
import io
from pathlib import Path

from shapely.geometry import box

import shf_glyph

ROOT = Path(__file__).resolve().parent.parent
SIZE = 48.0          # 画布 48×48
RADIUS = 10.0        # 圆角
GLYPH = 22.0         # 字形高度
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

    import cairosvg
    from PIL import Image
    png = cairosvg.svg2png(bytestring=svg.encode('utf-8'), output_width=824, output_height=824)
    body = Image.open(io.BytesIO(png)).convert('RGBA')
    canvas = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
    canvas.paste(body, (100, 100), body)
    icns = ROOT / 'platforms' / 'macos' / 'imk' / 'Resources' / 'HaifengWubi.icns'
    canvas.save(icns, format='ICNS')
    print(icns, icns.stat().st_size, '字节')


if __name__ == '__main__':
    main()
