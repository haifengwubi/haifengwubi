#!/usr/bin/env python3
"""生成 Windows 输入法用的图标（.ico，多尺寸）。

- hf.ico：键盘配置、设置程序和安装程序的图标：黑底圆角方块占满图标，标志字形约占底块的 65%，
  笔画粗细约为字高的 9%，与键盘列表里系统“五”相近；字用浅灰白（#E8E8E8），纯白在黑底上太扎眼。
  各尺寸单独绘制、对齐整像素，画法见 tools/brand_raster.py。
- ImeModeOn*.ico、ImeModeOff*.ico：任务栏输入指示器上的“中”“英”，
  浅色任务栏用深色字，深色任务栏用白色字（文件名带 Dark）。
用法：python3 tools/make_win_icons.py 输出目录
依赖：pip install cairocffi shapely pillow numpy（brand_raster 用）
"""
import io
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import brand_raster

ROOT = Path(__file__).resolve().parent.parent
FONT = '/usr/share/fonts/opentype/noto/NotoSansCJK-Medium.ttc'
FONT_INDEX = 2  # Noto Sans CJK SC


def save_ico(frames, path):
    frames = sorted(frames, key=lambda im: im.width, reverse=True)
    frames[0].save(path, format='ICO', sizes=[(im.width, im.height) for im in frames], append_images=frames[1:])


GLYPH_GREY = 0xE8       # 字的灰度：0xD0 偏暗，纯白扎眼，取两者中间


def brand_frame(size):
    """hf.ico 的一个尺寸：底块占满图标，画法见 tools/brand_raster.py。"""
    return brand_raster.plate_icon(size, GLYPH_GREY)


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
