#!/usr/bin/env python3
"""生成 macOS 菜单栏用的模板图标 hf.pdf（22×16 pt，PDF 矢量）。

大小、圆角与系统自带的“A”“五”“拼”等输入法图标一致：实心圆角矩形占满 22×16 pt，
海峰五笔的标志字形（直角 S 加一条略斜的竖线，见 tools/shf_glyph.py）镂空，高约 10.4 pt；
笔画 1.375 pt，与系统“五”同样粗（从输入法菜单的 Retina 截图量得系统“五”的笔画约 2.75 像素，
即 1.375 pt）；各笔画的上边、左边落在半磅格上，Retina 屏上对齐像素；斜竖略宽（1.575 pt），
免得看着比横画细。作为模板图像由系统按菜单栏配色着色，字的明暗随菜单栏，不用另调。

模板图像只看不透明度，所以镂空必须是路径上的真实空洞：从圆角矩形里减掉字形，
再用奇偶规则一次填充。不能用“清除”混合模式去擦——那会在 PDF 里变成透明度组或软蒙版，
macOS 画模板时不认，整个图标就成了一块黑。

用法：python3 tools/make_mac_icons.py 输出目录
依赖：pip install cairocffi shapely
"""
import sys
from pathlib import Path

import cairocffi as cairo
from shapely import affinity
from shapely.geometry import box

import shf_glyph

WIDTH, HEIGHT, RADIUS = 22.0, 16.0, 4.25   # 与系统图标相同：22×16 pt，圆角约 4 pt
STROKE, PITCH, SLANT = 1.375, 4.5, 1.575    # 笔画粗、相邻两笔上边的距离、斜竖宽（pt）；字高 1.375 + 2×4.5
LEFT, TOP = 6.0, 3.0                        # 字形左上角（pt），落在半磅格上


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


def draw(path, rise=0, drop=0):
    """rise、drop 是斜竖上端出头的长和整个字形下移的量（pt），海峰笔画的菜单栏图标用。"""
    plate = box(RADIUS, RADIUS, WIDTH - RADIUS, HEIGHT - RADIUS).buffer(RADIUS, quad_segs=32)
    glyph = affinity.translate(shf_glyph.glyph_grid(STROKE, PITCH - STROKE, SLANT, rise), LEFT, TOP + drop)
    shape = plate.difference(glyph)
    surface = cairo.PDFSurface(str(path), WIDTH, HEIGHT)
    fill_shape(cairo.Context(surface), shape)
    surface.finish()


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    draw(out / 'hf.pdf')


if __name__ == '__main__':
    main()
