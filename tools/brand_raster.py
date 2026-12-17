"""把海峰五笔的标志画成位图：深色圆角方块，上面是标志字形（见 shf_glyph.py）。

Windows 的 hf.ico（tools/make_win_icons.py）和 macOS 程序包图标 HaifengWubi.icns（tools/make_brand_icon.py）共用。
- 字形约占底块的 65%，笔画粗细约为字高的 9%，与系统“五”相近；
- 每个尺寸单独画：笔画粗细和间隔取整像素，横竖笔画边缘清楚；斜竖略加宽（至多 0.4 像素）；
- 字与底按线性光混合（伽马校正），过渡像素不发暗，细笔画也显得匀实。
依赖：pip install cairocffi shapely pillow numpy
"""
import math

import cairocffi as cairo
import numpy as np
from PIL import Image
from shapely import affinity

import shf_glyph

FRACTION = 0.65     # 字形高 ÷ 底块边长
STROKE = 0.09       # 笔画粗 ÷ 字形高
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


def plate_icon(canvas, grey, body=None):
    """画一张 canvas×canvas 的图标：边长 body 的底块居中（默认占满画布），字的灰度为 grey（0xFF 为纯白）。"""
    body = canvas if body is None else body
    off = (canvas - body) // 2
    target = body * FRACTION
    t = max(1, round(target * STROKE))
    gap = max(1, round((target - 3 * t) / 2))
    H = 3 * t + 2 * gap
    glyph = affinity.translate(shf_glyph.glyph_grid(t, gap, t + min(0.2 * t, 0.4)),
                               off + (body - H) // 2, off + (body - H) // 2)

    def plate(ctx):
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

    alpha, ink = _coverage(canvas, plate), _coverage(canvas, letter)
    level = _to_srgb(ink * _to_linear(np.float64(grey / 255)) + (1 - ink) * _to_linear(np.float64(PLATE_GREY / 255)))
    rgba = np.empty((canvas, canvas, 4), np.uint8)
    rgba[..., :3] = np.round(level * 255)[..., None]
    rgba[..., 3] = np.round(alpha * 255)
    return Image.fromarray(rgba, 'RGBA')
