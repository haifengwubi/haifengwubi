#!/usr/bin/env python3
"""生成 macOS 菜单栏用的模板图标 hf.pdf（22×16 pt，PDF 矢量）。

大小、圆角与系统自带的“A”“五”“拼”等输入法图标一致：实心圆角矩形占满 22×16 pt，
白色半角字母“HF”镂空，大写高度与系统图标里的字相当。作为模板图像由系统按菜单栏配色着色。

模板图像只看不透明度，所以镂空必须是路径上的真实空洞：先取字母轮廓并合并，再从圆角矩形里减掉，
最后用奇偶规则一次填充。不能用“清除”混合模式去擦——那会在 PDF 里变成透明度组或软蒙版，
macOS 画模板时不认，整个图标就成了一块黑。

字母取自 Inter Bold（SIL 开放字体许可），转成轮廓写进 PDF，不嵌入字体。
用法：python3 tools/make_mac_icons.py 输出目录
依赖：pip install cairocffi shapely；系统里装有 Inter 字体（fontconfig 能找到）。
"""
import sys
from pathlib import Path

import cairocffi as cairo
from shapely import affinity
from shapely.geometry import Polygon, box
from shapely.ops import unary_union

WIDTH, HEIGHT, RADIUS = 22.0, 16.0, 4.25   # 与系统图标相同：22×16 pt，圆角约 4 pt
CAP_HEIGHT = 8.4                            # 字母高度（系统“A”约 8.5 pt）
TRACKING = 0.6                              # 两个字母之间的空隙
FONT = 'Inter'


def glyph_outline(text, size=100):
    """用 cairo 取字形轮廓（拉平成折线），合并成一个多边形。"""
    surface = cairo.RecordingSurface(cairo.CONTENT_COLOR_ALPHA, None)
    ctx = cairo.Context(surface)
    ctx.select_font_face(FONT, cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    ctx.set_font_size(size)
    ctx.set_tolerance(0.01)
    ctx.move_to(0, 0)
    ctx.text_path(text)
    polygons, points = [], []
    for kind, pt in ctx.copy_path_flat():
        if kind == cairo.PATH_MOVE_TO:
            if len(points) >= 3:
                polygons.append(Polygon(points))
            points = [pt]
        elif kind == cairo.PATH_LINE_TO:
            points.append(pt)
        elif kind == cairo.PATH_CLOSE_PATH:
            if len(points) >= 3:
                polygons.append(Polygon(points))
            points = []
    if len(points) >= 3:
        polygons.append(Polygon(points))
    # H、F 没有内部空洞，各段轮廓一律当实心合并（变体字体的笔画轮廓可能互相重叠）
    return unary_union([p.buffer(0) for p in polygons])


def letters(text):
    probe = glyph_outline('H')
    scale = CAP_HEIGHT / (probe.bounds[3] - probe.bounds[1])
    parts, x = [], 0.0
    for ch in text:
        g = glyph_outline(ch)
        g = affinity.translate(g, -g.bounds[0], 0)
        g = affinity.scale(g, scale, scale, origin=(0, 0))
        g = affinity.translate(g, x, 0)
        parts.append(g)
        x = g.bounds[2] + TRACKING
    shape = unary_union(parts)
    x0, y0, x1, y1 = shape.bounds
    return affinity.translate(shape, (WIDTH - (x1 - x0)) / 2 - x0, (HEIGHT - (y1 - y0)) / 2 - y0)


def draw(path, text):
    plate = box(RADIUS, RADIUS, WIDTH - RADIUS, HEIGHT - RADIUS).buffer(RADIUS, quad_segs=32)
    shape = plate.difference(letters(text))
    surface = cairo.PDFSurface(str(path), WIDTH, HEIGHT)
    ctx = cairo.Context(surface)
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
    surface.finish()


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    draw(out / 'hf.pdf', 'HF')


if __name__ == '__main__':
    main()
