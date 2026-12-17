#!/usr/bin/env python3
"""生成 Windows 输入法用的图标（.ico，多尺寸）。

- hf.ico：键盘配置、设置程序和安装程序的图标：黑底圆角方块占满图标，标志字形（见 tools/shf_glyph.py）
  约占底块的 65%，四周留出空当；笔画粗细约为字高的 9%，与键盘列表里系统“五”相近；
  字用灰白色（#D0D0D0），纯白在黑底上太扎眼（macOS 菜单栏图标和方形图标另有一套，不受影响）。
  各尺寸单独绘制，横竖笔画对齐整像素，16、20、24 像素也清楚。
- ImeModeOn*.ico、ImeModeOff*.ico：任务栏输入指示器上的“中”“英”，
  浅色任务栏用深色字，深色任务栏用白色字（文件名带 Dark）。
用法：python3 tools/make_win_icons.py 输出目录
依赖：pip install cairocffi shapely pillow numpy
"""
import io
import sys
from pathlib import Path

import math

import cairocffi as cairo
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import Polygon, box
from shapely.ops import unary_union

import shf_glyph

ROOT = Path(__file__).resolve().parent.parent
FONT = '/usr/share/fonts/opentype/noto/NotoSansCJK-Medium.ttc'
FONT_INDEX = 2  # Noto Sans CJK SC


def save_ico(frames, path):
    frames = sorted(frames, key=lambda im: im.width, reverse=True)
    frames[0].save(path, format='ICO', sizes=[(im.width, im.height) for im in frames], append_images=frames[1:])


GLYPH_FRACTION = 0.65   # 字形高 ÷ 底块边长
STROKE = 0.09           # 笔画粗 ÷ 字形高（系统“五”约 0.09）
GLYPH_GREY = 0xD0       # 字的灰度（0xFF 为纯白）
PLATE_RADIUS = 0.208    # 圆角 ÷ 边长，与 icons/haifengwubi.svg 一致


def brand_frame(size):
    """画一个尺寸的 hf.ico 图像：三横的粗细、间隔和三竖的间隔都取整像素，中间一竖照常略斜。

    斜的一竖边缘全是半透明的过渡像素，小尺寸下看着比横画细、发灰，所以加宽一点（至多 0.4 像素）；
    字与黑底按线性光混合（伽马校正），过渡像素不发暗，细笔画也显得匀实。
    """
    target = size * GLYPH_FRACTION
    t = max(1, round(target * STROKE))
    gap = max(1, round((target - 3 * t) / 2))
    H = W = 3 * t + 2 * gap                 # 横向也是三竖两空，与纵向等距
    ox, oy = (size - W) // 2, (size - H) // 2
    m0, m1 = gap + t, gap + 2 * t           # 中横的上下边
    ts = t + min(0.2 * t, 0.4)              # 斜竖的宽
    xs = t + gap + (t - ts) / 2             # 斜竖（不斜时）的左边
    d = H / 2 * math.tan(math.radians(shf_glyph.LEAN))
    glyph = unary_union([
        box(0, 0, W, t), box(0, 0, t, m1), box(0, m0, W, m1), box(W - t, m0, W, H), box(0, H - t, W, H),
        Polygon([(xs + d, 0), (xs + ts + d, 0), (xs + ts - d, H), (xs - d, H)]),
    ])

    def coverage(draw):
        surface = cairo.ImageSurface(cairo.FORMAT_A8, size, size)
        draw(cairo.Context(surface))
        surface.flush()
        a = np.frombuffer(surface.get_data(), np.uint8).reshape(size, surface.get_stride())[:, :size]
        return a.astype(np.float64) / 255

    def plate(ctx):
        r = size * PLATE_RADIUS
        ctx.arc(size - r, r, r, -math.pi / 2, 0)
        ctx.arc(size - r, size - r, r, 0, math.pi / 2)
        ctx.arc(r, size - r, r, math.pi / 2, math.pi)
        ctx.arc(r, r, r, math.pi, 3 * math.pi / 2)
        ctx.close_path()
        ctx.fill()

    def letter(ctx):
        for poly in getattr(glyph, 'geoms', [glyph]):
            for ring in [poly.exterior] + list(poly.interiors):
                pts = list(ring.coords)
                ctx.move_to(ox + pts[0][0], oy + pts[0][1])
                for x, y in pts[1:]:
                    ctx.line_to(ox + x, oy + y)
                ctx.close_path()
        ctx.fill()

    def to_linear(v):
        return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)

    def to_srgb(v):
        return np.where(v <= 0.0031308, v * 12.92, 1.055 * np.power(v, 1 / 2.4) - 0.055)

    alpha, ink = coverage(plate), coverage(letter)
    grey = to_srgb(ink * to_linear(np.float64(GLYPH_GREY / 255)) + (1 - ink) * to_linear(np.float64(0x22 / 255)))
    rgba = np.empty((size, size, 4), np.uint8)
    rgba[..., :3] = np.round(grey * 255)[..., None]
    rgba[..., 3] = np.round(alpha * 255)
    return Image.fromarray(rgba, 'RGBA')


def brand_icon(path):
    sizes = [256, 96, 80, 72, 64, 60, 48, 40, 36, 32, 30, 24, 20, 16]
    save_ico([brand_frame(s) for s in sizes], path)


def glyph_icon(text, color, path):
    frames = []
    for s in [48, 40, 32, 24, 20, 16]:
        im = Image.new('RGBA', (s, s), (0, 0, 0, 0))
        draw = ImageDraw.Draw(im)
        font = ImageFont.truetype(FONT, int(round(s * 0.92)), index=FONT_INDEX)
        left, top, right, bottom = draw.textbbox((0, 0), text, font=font)
        x = (s - (right - left)) / 2 - left
        y = (s - (bottom - top)) / 2 - top
        draw.text((x, y), text, font=font, fill=color)
        frames.append(im)
    save_ico(frames, path)


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    brand_icon(out / 'hf.ico')
    dark, light = (32, 32, 32, 255), (255, 255, 255, 255)
    glyph_icon('中', dark, out / 'ImeModeOn.ico')
    glyph_icon('英', dark, out / 'ImeModeOff.ico')
    glyph_icon('中', light, out / 'ImeModeOnDark.ico')
    glyph_icon('英', light, out / 'ImeModeOffDark.ico')


if __name__ == '__main__':
    main()
