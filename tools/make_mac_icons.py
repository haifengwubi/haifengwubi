#!/usr/bin/env python3
"""生成 macOS 菜单栏用的模板图标（16×16 pt，PDF 矢量）。

图标是实心圆角方块，数字“86”“98”镂空，作为模板图像由系统按菜单栏配色着色。
数字的笔画与 icons/ 下彩色图标相同（48 单位坐标系）。
用法：python3 tools/make_mac_icons.py 输出目录
"""
import math
import sys
from pathlib import Path

import cairocffi as cairo

STROKE = 3.6


def ellipse(ctx, cx, cy, rx, ry):
    ctx.save()
    ctx.translate(cx, cy)
    ctx.scale(rx, ry)
    ctx.new_sub_path()
    ctx.arc(0, 0, 1, 0, 2 * math.pi)
    ctx.restore()


def eight(ctx, x):
    ellipse(ctx, x, 18.6, 4.9, 4.7)
    ellipse(ctx, x, 29.1, 5.9, 5.6)


def six(ctx, x):
    ellipse(ctx, x, 29, 5.7, 5.7)
    ctx.new_sub_path()
    ctx.move_to(x - 5.7, 29)
    ctx.curve_to(x - 5.7, 20, x - 2.4, 14.2, x + 4.2, 14.2)


def nine(ctx, x):
    ellipse(ctx, x, 19.2, 5.7, 5.7)
    ctx.new_sub_path()
    ctx.move_to(x + 5.7, 19.2)
    ctx.curve_to(x + 5.7, 28.5, x + 2.4, 34.3, x - 4.2, 34.3)


def rounded_rect(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()


def draw(path, digits):
    surface = cairo.PDFSurface(str(path), 16, 16)
    ctx = cairo.Context(surface)
    ctx.scale(16 / 48, 16 / 48)
    rounded_rect(ctx, 2, 2, 44, 44, 10)
    ctx.set_source_rgba(0, 0, 0, 1)
    ctx.fill()
    ctx.set_operator(cairo.OPERATOR_CLEAR)
    ctx.set_line_width(STROKE)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    digits(ctx)
    ctx.stroke()
    surface.finish()


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    draw(out / 'hf86.pdf', lambda c: (eight(c, 15), six(c, 33)))
    draw(out / 'hf98.pdf', lambda c: (nine(c, 15), eight(c, 33)))


if __name__ == '__main__':
    main()
