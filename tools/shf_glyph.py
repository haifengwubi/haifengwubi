"""海峰五笔的标志字形：直角 S 中间插一条竖线。

暗含三层意思：整体是 S；竖线加中横的右半、右下一竖是小写 h；竖线加上横的右半、中横是小写 f——
即孙海峰 Shf；乍看又像“五”字，五笔的“五”。竖线像系统“五”字的竖那样略斜（上端偏右、下端偏左），
两端只到上下横为止，不出头。海峰笔画用同一个标志，只是竖线的上端出头。

坐标以字形左上角为原点，y 向下；宽、高相等。macOS 菜单栏图标（tools/make_mac_icons.py）和
各种方形图标（tools/brand_raster.py）都用这里的字形。
"""
import math

from shapely.geometry import Polygon, box
from shapely.ops import unary_union

LEAN = 12.0      # 竖线的斜度（度），照系统“五”字的竖


def glyph_grid(t, gap, slant=None, rise=0):
    """按给定的笔画粗 t、间隔 gap 画字形：纵横都是三笔两空，宽高 3t + 2gap，t、gap 取整就能对齐像素。

    slant 是中间斜竖的宽（默认同 t）。斜竖边缘全是半透明的过渡像素，小图标里看着比横画细，可略加宽。
    rise 是斜竖上端沿原来的斜度伸出上横之外的高度，海峰笔画的标志用；下端不动。
    """
    H = W = 3 * t + 2 * gap
    ts = t if slant is None else slant
    m0, m1 = gap + t, gap + 2 * t
    xs = t + gap + (t - ts) / 2
    k = math.tan(math.radians(LEAN))
    d = H / 2 * k
    top = d + rise * k
    return unary_union([
        box(0, 0, W, t), box(0, 0, t, m1), box(0, m0, W, m1), box(W - t, m0, W, H), box(0, H - t, W, H),
        Polygon([(xs + top, -rise), (xs + ts + top, -rise), (xs + ts - d, H), (xs - d, H)]),
    ])
