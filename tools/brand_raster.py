"""把海峰五笔、海峰笔画的标志画成方形图标：圆角方块，上面是标志字形（见 shf_glyph.py）。

各平台的方形图标都用这一种画法，只差颜色：
- Linux 的图标，底块一种颜色：海峰五笔 86 版深蓝，98 版深红；海峰笔画简化码深绿，全息码紫；
- Windows、macOS 和主页的图标，底块两种颜色各占一边，左蓝右红、左绿右紫，以标志里那条斜竖的中线为界；
- 只能用单色的地方，深灰底、白字。
画法：
- 字形约占底块的 65%；
- 笔画与 Windows 键盘列表里系统“五”同样粗：按屏幕实际发出的光折算，系统“五”在 150% 缩放下
  （图标 30 像素）笔画约 2.7 像素，即图标边长的 9%（只数像素灰度是 2.06 像素，但它边缘的灰像素
  比看上去更“黑”，按光量算要粗些）；
- 每个尺寸单独画：各笔画的上边、左边对齐整像素，另一边按粗细留过渡像素；斜竖略加宽（至多 0.2 像素）；
- 两色的分界照斜竖的中线直延到底块的上下两边，跟着字走，压在字底下；
- 字与底、底块的两种颜色，都按线性光混合（伽马校正），过渡像素的亮度与实际光量相符；
- 海峰笔画的标志，斜竖上端出头，长为笔画粗的 1.25 倍，边长 64 像素以下的图标取整像素；
  整个字形下移出头长的一半，也取整像素。
依赖：pip install cairocffi shapely pillow numpy
"""
import math
from fractions import Fraction

import cairocffi as cairo
import numpy as np
from PIL import Image
from shapely import affinity

import shf_glyph

FRACTION = 0.65     # 字形高 ÷ 底块边长
STROKE = 0.09       # 笔画粗 ÷ 底块边长（与系统“五”同样粗，见上）
RADIUS = 0.208      # 圆角 ÷ 底块边长
RISE = Fraction(5, 4)     # 海峰笔画的斜竖出头长 ÷ 笔画粗

GREY = (0x22,) * 3                                       # 单色图标的底
BLUE, RED = (0x18, 0x3C, 0x78), (0x8B, 0x1E, 0x1E)       # 海峰五笔：86 版，98 版
GREEN, PURPLE = (0x1E, 0x5F, 0x3A), (0x7A, 0x3F, 0xA8)   # 海峰笔画：简化码，全息码
INK, WHITE = 0xE8, 0xFF   # 字的灰度：系统列表里用浅灰白，纯白太扎眼；macOS 程序包和主页的图标用纯白

SVG_SIZE = 48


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


def _half_up(x):
    """四舍五入取整（Python 的 round 遇 .5 取偶数）。"""
    return math.floor(Fraction(x) + Fraction(1, 2))


def rise_and_drop(body):
    """海峰笔画的标志在边长 body 的底块上：斜竖出头的长，整个字形下移的量（像素）。"""
    e = Fraction(body) * Fraction(str(STROKE)) * RISE
    if body < 64:
        e = Fraction(_half_up(e))
    return float(e), _half_up(e / 2)


def _metrics(body, off, rise):
    """笔画粗、相邻两笔上边（左边）的距离（取整像素）、字形左上角的横纵坐标、斜竖出头的长。"""
    t = body * STROKE
    pitch = max(2, round((body * FRACTION - t) / 2))
    start = off + int((body - (t + 2 * pitch)) // 2)
    e, drop = rise_and_drop(body) if rise else (0, 0)
    return t, pitch, start, start + drop, e


def glyph_layout(body, off=0, rise=False):
    """边长 body 的底块（左上角在 off, off）上的标志字形，各笔画的上边、左边对齐整像素。rise 为真时斜竖出头。"""
    t, pitch, x, y, e = _metrics(body, off, rise)
    return affinity.translate(shf_glyph.glyph_grid(t, pitch - t, t + min(0.1 * t, 0.2), e), x, y)


def seam(at, body, off=0, rise=False):
    """底块两种颜色的分界：斜竖的中线在高度 at 处的横坐标。"""
    t, pitch, x, y, _ = _metrics(body, off, rise)
    half = (t + 2 * pitch) / 2
    return x + half + (y + half - at) * math.tan(math.radians(shf_glyph.LEAN))


def _is_pair(plate):
    return isinstance(plate[0], (tuple, list))


def plate_icon(canvas, grey, body=None, plate=GREY, rise=False):
    """画一张 canvas×canvas 的图标：边长 body 的底块居中（默认占满画布），字的灰度为 grey（0xFF 为纯白）。

    plate 是底块的颜色 (R, G, B)；给两个颜色，就以斜竖的中线为界，左右各占一边。
    """
    body = canvas if body is None else body
    off = (canvas - body) // 2
    glyph = glyph_layout(body, off, rise)

    def plate_shape(ctx):
        r = body * RADIUS
        x0, y0, x1, y1 = off, off, off + body, off + body
        ctx.arc(x1 - r, y0 + r, r, -math.pi / 2, 0)
        ctx.arc(x1 - r, y1 - r, r, 0, math.pi / 2)
        ctx.arc(x0 + r, y1 - r, r, math.pi / 2, math.pi)
        ctx.arc(x0 + r, y0 + r, r, math.pi, 3 * math.pi / 2)
        ctx.close_path()
        ctx.fill()

    def left_side(ctx):
        ctx.move_to(0, 0)
        ctx.line_to(seam(0, body, off, rise), 0)
        ctx.line_to(seam(canvas, body, off, rise), canvas)
        ctx.line_to(0, canvas)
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

    def light(color):
        return _to_linear(np.array(color, np.float64) / 255)

    alpha, ink = _coverage(canvas, plate_shape), _coverage(canvas, letter)
    if _is_pair(plate):
        side = _coverage(canvas, left_side)[..., None]
        ground = side * light(plate[0]) + (1 - side) * light(plate[1])
    else:
        ground = light(plate)
    ink = ink[..., None]
    level = _to_srgb(ink * _to_linear(np.float64(grey / 255)) + (1 - ink) * ground)
    rgba = np.empty((canvas, canvas, 4), np.uint8)
    rgba[..., :3] = np.round(level * 255)
    rgba[..., 3] = np.round(alpha * 255)
    return Image.fromarray(rgba, 'RGBA')


def _num(v):
    return ('%.3f' % v).rstrip('0').rstrip('.')


def _path_data(shape):
    parts = []
    for poly in getattr(shape, 'geoms', [shape]):
        for ring in [poly.exterior] + list(poly.interiors):
            pts = list(ring.coords)[:-1]
            parts.append('M' + ' L'.join('%s %s' % (_num(x), _num(y)) for x, y in pts) + ' Z')
    return ' '.join(parts)


def plate_svg(title, grey, plate=GREY, rise=False):
    """同一张图标的 SVG，48×48，笔画按 48 像素对齐整像素。

    两种颜色的底块，先铺满右边的颜色，再盖上左边那一块，整体裁成圆角方块；两块若边对边拼，中间会漏出细缝。
    """
    s = SVG_SIZE
    rect = '<rect width="%d" height="%d" rx="%s"%%s/>' % (s, s, _num(s * RADIUS))
    if _is_pair(plate):
        left, right = ('%02x%02x%02x' % c for c in plate)
        ground = ('  <clipPath id="plate">%s</clipPath>\n' % (rect % '')
                  + '  <g clip-path="url(#plate)">\n'
                  + '    <path fill="#%s" d="M0 0 H%d V%d H0 Z"/>\n' % (right, s, s)
                  + '    <path fill="#%s" d="M0 0 H%s L%s %d H0 Z"/>\n'
                  % (left, _num(seam(0, s, rise=rise)), _num(seam(s, s, rise=rise)), s)
                  + '  </g>\n')
    else:
        ground = '  %s\n' % (rect % (' fill="#%02x%02x%02x"' % tuple(plate)))
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {s} {s}" width="{s}" height="{s}">\n'
            '  <title>{title}</title>\n{ground}'
            '  <path fill="#{ink}" d="{d}"/>\n'
            '</svg>\n').format(s=s, title=title, ground=ground, ink=('%02x' % grey) * 3,
                               d=_path_data(glyph_layout(s, rise=rise)))


def save_icns(path, grey, plate, rise=False):
    """macOS 程序包的图标：底块占画布的 824/1024，四周各留约 10%；每个尺寸单独画，16 pt@2x 即 32 像素起。"""
    frames = [plate_icon(n, grey, body=round(n * 824 / 1024), plate=plate, rise=rise)
              for n in (1024, 512, 256, 128, 64, 32)]
    frames[0].save(path, format='ICNS', append_images=frames[1:])


def save_ico(frames, path):
    """Windows 的多尺寸图标。"""
    frames = sorted(frames, key=lambda im: im.width, reverse=True)
    frames[0].save(path, format='ICO', sizes=[(im.width, im.height) for im in frames], append_images=frames[1:])


def keyboard_ico(path, plate, rise=False):
    """Windows 键盘列表、安装程序、设置程序用的图标：底块占满图标，各尺寸单独画。"""
    sizes = [256, 96, 80, 72, 64, 60, 48, 40, 36, 32, 30, 24, 20, 16]
    save_ico([plate_icon(s, INK, plate=plate, rise=rise) for s in sizes], path)
