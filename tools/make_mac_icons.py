#!/usr/bin/env python3
"""生成 macOS 菜单栏用的模板图标 hf.pdf（22×16 pt，PDF 矢量）。

大小、圆角与系统自带的“A”“五”“拼”等输入法图标一致：实心圆角矩形占满 22×16 pt，
海峰五笔的标志字形（直角 S 加一条略斜的竖线，见 tools/shf_glyph.py）镂空，高约 9.6 pt，
与系统图标里的字相当。作为模板图像由系统按菜单栏配色着色。

模板图像只看不透明度，所以镂空必须是路径上的真实空洞：从圆角矩形里减掉字形，
再用奇偶规则一次填充。不能用“清除”混合模式去擦——那会在 PDF 里变成透明度组或软蒙版，
macOS 画模板时不认，整个图标就成了一块黑。

用法：python3 tools/make_mac_icons.py 输出目录
依赖：pip install cairocffi shapely
"""
import sys
from pathlib import Path

import cairocffi as cairo
from shapely.geometry import box

import shf_glyph

WIDTH, HEIGHT, RADIUS = 22.0, 16.0, 4.25   # 与系统图标相同：22×16 pt，圆角约 4 pt
GLYPH_HEIGHT = 9.6                          # 字形高度（系统“五”约 8 pt 高、11 pt 宽）


def fill_shape(ctx, shape):
    for poly in getattr(shape, 'geoms', [shape]):
        for ring in [poly.exterior] + list(poly.interiors):
            coords = list(ring.coords)
            ctx.move_to(*coords[0])
            for pt in coords[1:]:
                ctx.line_to(*pt)
            ctx.close_path()
    ctx.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)
    ctx.set_source_rgb(0, 0, 0)
    ctx.fill()


def draw(path):
    plate = box(RADIUS, RADIUS, WIDTH - RADIUS, HEIGHT - RADIUS).buffer(RADIUS, quad_segs=32)
    shape = plate.difference(shf_glyph.centered(GLYPH_HEIGHT, WIDTH / 2, HEIGHT / 2))
    surface = cairo.PDFSurface(str(path), WIDTH, HEIGHT)
    fill_shape(cairo.Context(surface), shape)
    surface.finish()


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    draw(out / 'hf.pdf')


if __name__ == '__main__':
    main()
