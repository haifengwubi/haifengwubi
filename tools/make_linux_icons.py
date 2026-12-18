#!/usr/bin/env python3
"""生成 Linux 版两个码表的图标。

与 Windows 的 hf.ico 同一画法：底块占满图标，标志字形约占底块的 65%，笔画与系统“五”同样粗，字用浅灰白
（画法见 tools/brand_raster.py）；只是底色不同：86 版深蓝，98 版深红。

- icons/wubi-haifeng86.svg、icons/wubi-haifeng98.svg：IBus 装到 /usr/share/ibus-table/icons/，
  Fcitx5 装到图标主题的 scalable 目录；笔画按 48 像素对齐整像素。
- icons/linux/wubi-haifeng{86,98}-{16,22,24,32,48,64,128}.png：各尺寸单独画、对齐整像素，
  装进 hicolor 图标主题，Fcitx5 托盘等处的小图标用。
文件名与发行版 ibus-table-chinese 里海峰五笔的图标相同（wubi-haifeng86.svg），装上后直接替换旧图标。

用法：python3 tools/make_linux_icons.py
依赖：pip install cairocffi shapely pillow numpy
"""
from pathlib import Path

import brand_raster

ROOT = Path(__file__).resolve().parent.parent
PLATES = {'86': (0x18, 0x3C, 0x78), '98': (0x8B, 0x1E, 0x1E)}   # 86 深蓝，98 深红
GLYPH_GREY = 0xE8        # 与 Windows 的 hf.ico 相同
PNG_SIZES = (16, 22, 24, 32, 48, 64, 128)
SVG_SIZE = 48


def path_data(shape):
    parts = []
    for poly in getattr(shape, 'geoms', [shape]):
        for ring in [poly.exterior] + list(poly.interiors):
            pts = list(ring.coords)[:-1]
            parts.append('M' + ' L'.join('%s %s' % (_num(x), _num(y)) for x, y in pts) + ' Z')
    return ' '.join(parts)


def _num(v):
    return ('%.3f' % v).rstrip('0').rstrip('.')


def svg(v):
    s = SVG_SIZE
    r = s * brand_raster.RADIUS
    glyph = brand_raster.glyph_layout(s)
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {s} {s}" width="{s}" height="{s}">\n'
            '  <title>海峰五笔{v}</title>\n'
            '  <rect width="{s}" height="{s}" rx="{r}" fill="#{plate}"/>\n'
            '  <path fill="#{ink}" d="{d}"/>\n'
            '</svg>\n').format(s=s, v=v, r=_num(r), plate='%02x%02x%02x' % PLATES[v],
                               ink=('%02x' % GLYPH_GREY) * 3, d=path_data(glyph))


def main():
    (ROOT / 'icons' / 'linux').mkdir(parents=True, exist_ok=True)
    for v, plate in PLATES.items():
        out = ROOT / 'icons' / ('wubi-haifeng%s.svg' % v)
        out.write_text(svg(v), encoding='utf-8')
        print(out)
        for n in PNG_SIZES:
            png = ROOT / 'icons' / 'linux' / ('wubi-haifeng%s-%d.png' % (v, n))
            brand_raster.plate_icon(n, GLYPH_GREY, plate=plate).save(png)
        print(ROOT / 'icons' / 'linux', 'PNG', ', '.join(map(str, PNG_SIZES)))


if __name__ == '__main__':
    main()
