"""把海峰五笔的标志画成位图：深色圆角方块，上面是标志字形（见 shf_glyph.py）。

Windows 的 hf.ico（tools/make_win_icons.py）和 macOS 程序包图标 HaifengWubi.icns（tools/make_brand_icon.py）共用。
- 字形约占底块的 65%；
- 笔画与 Windows 键盘列表里系统“五”同样粗：按屏幕实际发出的光折算，系统“五”在 150% 缩放下
  （图标 30 像素）笔画约 2.7 像素，即图标边长的 9%（只数像素灰度是 2.06 像素，但它边缘的灰像素
  比看上去更“黑”，按光量算要粗些）；
- 每个尺寸单独画：各笔画的上边、左边对齐整像素，另一边按粗细留过渡像素；斜竖略加宽（至多 0.2 像素）；
- 字与底按线性光混合（伽马校正），过渡像素的亮度与实际光量相符。
依赖：pip install cairocffi shapely pillow numpy
"""
import math

import cairocffi as cairo
import numpy as np
from PIL import Image
from shapely import affinity

import shf_glyph

FRACTION = 0.65     # 字形高 ÷ 底块边长
STROKE = 0.09       # 笔画粗 ÷ 底块边长（与系统“五”同样粗，见上）
RADIUS = 0.208      # 圆角 ÷ 底块边长
PLATE_GREY = 0x22   # 底块的灰度


def _to_linear(v):
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def _to_srgb(v):
    return np.where(v <= 0.0031308, v * 12.92, 1.055 * np.power(v, 1 / 2.4) - 0.055)


def _coverage(size, draw):
    surface = cairo.ImageSurface(cairo.FORMAT_A8, size, size)
    draw(cairo.Context(surface))
    surface.flush()
    a = np.frombuffer(surface.get_data(), np.uint8).reshape(size, surface.get_stride())[:, :size]
    return a.astype(np.float64) / 255


def glyph_layout(body, off=0):
    """边长 body 的底块（左上角在 off, off）上的标志字形，各笔画的上边、左边对齐整像素。"""
    t = body * STROKE
    pitch = max(2, round((body * FRACTION - t) / 2))   # 相邻两笔上边（左边）的距离，取整像素
    H = t + 2 * pitch
    start = off + int((body - H) // 2)
    return affinity.translate(shf_glyph.glyph_grid(t, pitch - t, t + min(0.1 * t, 0.2)), start, start)


def plate_icon(canvas, grey, body=None, plate=None):
    """画一张 canvas×canvas 的图标：边长 body 的底块居中（默认占满画布），字的灰度为 grey（0xFF 为纯白）。

    plate 是底块的颜色 (R, G, B)，默认为深灰 PLATE_GREY。
    """
    body = canvas if body is None else body
    off = (canvas - body) // 2
    glyph = glyph_layout(body, off)
    plate_rgb = np.array(plate if plate is not None else (PLATE_GREY,) * 3, np.float64) / 255

    def plate_shape(ctx):
        r = body * RADIUS
        x0, y0, x1, y1 = off, off, off + body, off + body
        ctx.arc(x1 - r, y0 + r, r, -math.pi / 2, 0)
        ctx.arc(x1 - r, y1 - r, r, 0, math.pi / 2)
        ctx.arc(x0 + r, y1 - r, r, math.pi / 2, math.pi)
        ctx.arc(x0 + r, y0 + r, r, math.pi, 3 * math.pi / 2)
        ctx.close_path()
        ctx.fill()

    def letter(ctx):
        for poly in getattr(glyph, 'geoms', [glyph]):
            for ring in [poly.exterior] + list(poly.interiors):
                pts = list(ring.coords)
                ctx.move_to(*pts[0])
                for pt in pts[1:]:
                    ctx.line_to(*pt)
                ctx.close_path()
        ctx.fill()

    alpha, ink = _coverage(canvas, plate_shape), _coverage(canvas, letter)
    ink = ink[..., None]
    level = _to_srgb(ink * _to_linear(np.float64(grey / 255)) + (1 - ink) * _to_linear(plate_rgb))
    rgba = np.empty((canvas, canvas, 4), np.uint8)
    rgba[..., :3] = np.round(level * 255)
    rgba[..., 3] = np.round(alpha * 255)
    return Image.fromarray(rgba, 'RGBA')
