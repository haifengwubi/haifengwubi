#!/usr/bin/env python3
"""生成 macOS 菜单栏用的模板图标（16×16 pt，PDF 矢量）。

图标是实心圆角方块，数字“86”“98”镂空，作为模板图像由系统按菜单栏配色着色，
样子与系统自带的“五”“拼”等图标一致。数字的笔画与 icons/ 下彩色图标相同（48 单位坐标系）。

模板图像只看不透明度，所以镂空必须是路径上的真实空洞：先把数字笔画按笔宽
扩成轮廓并合并，再从圆角方块里减掉，最后用奇偶规则一次填充。不能用“清除”
混合模式去擦——那会在 PDF 里变成透明度组或软蒙版，macOS 画模板时不认，
整个图标就成了一块黑方块。

用法：python3 tools/make_mac_icons.py 输出目录
依赖：pip install cairocffi shapely
"""
import math
import sys
from pathlib import Path

import cairocffi as cairo
from shapely.geometry import LineString, MultiPolygon, Polygon, box
from shapely.ops import unary_union

STROKE = 3.6        # 数字笔宽（48 单位）
SQUARE = (2, 2, 46, 46)
RADIUS = 10
SAMPLES = 160       # 每个椭圆、每段曲线取的点数


def ellipse(cx, cy, rx, ry):
    pts = [(cx + rx * math.cos(2 * math.pi * i / SAMPLES),
            cy + ry * math.sin(2 * math.pi * i / SAMPLES)) for i in range(SAMPLES + 1)]
    return LineString(pts)


def bezier(p0, p1, p2, p3):
    pts = []
    for i in range(SAMPLES + 1):
        t = i / SAMPLES
        u = 1 - t
        pts.append((u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0],
                    u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1]))
    return LineString(pts)


def eight(x):
    return [ellipse(x, 18.6, 4.9, 4.7), ellipse(x, 29.1, 5.9, 5.6)]


def six(x):
    return [ellipse(x, 29, 5.7, 5.7),
            bezier((x - 5.7, 29), (x - 5.7, 20), (x - 2.4, 14.2), (x + 4.2, 14.2))]


def nine(x):
    return [ellipse(x, 19.2, 5.7, 5.7),
            bezier((x + 5.7, 19.2), (x + 5.7, 28.5), (x + 2.4, 34.3), (x - 4.2, 34.3))]


def outline(lines):
    """笔画中线 → 按笔宽扩出的实心轮廓（圆头、圆角），全部合并。"""
    return unary_union([ln.buffer(STROKE / 2, quad_segs=24, cap_style='round', join_style='round')
                        for ln in lines])


def rounded_square():
    x0, y0, x1, y1 = SQUARE
    return box(x0 + RADIUS, y0 + RADIUS, x1 - RADIUS, y1 - RADIUS).buffer(RADIUS, quad_segs=32)


def add_ring(ctx, coords):
    coords = list(coords)
    ctx.move_to(*coords[0])
    for pt in coords[1:]:
        ctx.line_to(*pt)
    ctx.close_path()


def draw(path, lines):
    shape = rounded_square().difference(outline(lines))
    polygons = shape.geoms if isinstance(shape, MultiPolygon) else [shape]
    surface = cairo.PDFSurface(str(path), 16, 16)
    ctx = cairo.Context(surface)
    ctx.scale(16 / 48, 16 / 48)
    for poly in polygons:
        assert isinstance(poly, Polygon)
        add_ring(ctx, poly.exterior.coords)
        for hole in poly.interiors:
            add_ring(ctx, hole.coords)
    ctx.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)
    ctx.set_source_rgb(0, 0, 0)
    ctx.fill()
    surface.finish()


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    draw(out / 'hf86.pdf', eight(15) + six(33))
    draw(out / 'hf98.pdf', nine(15) + eight(33))


if __name__ == '__main__':
    main()
