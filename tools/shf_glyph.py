"""海峰五笔的标志字形：直角 S 中间插一条竖线。

暗含三层意思：整体是 S；竖线加中横的右半、右下一竖是小写 h；竖线加上横的右半、中横是小写 f——
即孙海峰 Shf；乍看又像“五”字，五笔的“五”。竖线像系统“五”字的竖那样略斜（上端偏右、下端偏左），
两端只到上下横为止，不出头。

坐标以字形左上角为原点，y 向下；宽、高相等。macOS 菜单栏图标（tools/make_mac_icons.py）、
Windows 和 macOS 程序包的图标（tools/brand_raster.py）、主页用的方形图标（tools/make_brand_icon.py）
都用这里的字形。
"""
import math

from shapely import affinity
from shapely.geometry import Polygon, box
from shapely.ops import unary_union

RATIO = 1.0      # 宽 ÷ 高
STROKE = 0.17    # 笔画粗细 ÷ 高
LEAN = 12.0      # 竖线的斜度（度），照系统“五”字的竖


def glyph(height=1.0):
    """返回高为 height 的字形（shapely 多边形）。"""
    H = height
    W, t = H * RATIO, H * STROKE
    m0, m1 = (H - t) / 2, (H + t) / 2
    x = (W - t) / 2
    d = H / 2 * math.tan(math.radians(LEAN))
    parts = [
        box(0, 0, W, t),             # 上横
        box(0, 0, t, m1),            # 左上竖
        box(0, m0, W, m1),           # 中横
        box(W - t, m0, W, H),        # 右下竖
        box(0, H - t, W, H),         # 下横
        Polygon([(x + d, 0), (x + t + d, 0), (x + t - d, H), (x - d, H)]),   # 中间一竖，略斜
    ]
    return unary_union(parts)


def centered(height, cx, cy):
    """字形放在 (cx, cy) 居中处，高为 height。"""
    g = glyph(height)
    return affinity.translate(g, cx - height * RATIO / 2, cy - height / 2)


def glyph_grid(t, gap, slant=None, width=None):
    """按给定的笔画粗 t、间隔 gap 画字形：纵向三横两空，高 3t + 2gap，t、gap 取整就能对齐像素。

    width 是字宽（默认与高相等）：左上竖、右下竖贴着两边，中间斜竖居中。
    slant 是中间斜竖的宽（默认同 t）。斜竖边缘全是半透明的过渡像素，小图标里看着比横画细，可略加宽。
    """
    H = 3 * t + 2 * gap
    W = H if width is None else width
    ts = t if slant is None else slant
    m0, m1 = gap + t, gap + 2 * t
    xs = (W - ts) / 2
    d = H / 2 * math.tan(math.radians(LEAN))
    return unary_union([
        box(0, 0, W, t), box(0, 0, t, m1), box(0, m0, W, m1), box(W - t, m0, W, H), box(0, H - t, W, H),
        Polygon([(xs + d, 0), (xs + ts + d, 0), (xs + ts - d, H), (xs - d, H)]),
    ])
