#!/usr/bin/env python3
"""生成 Windows 输入法用的图标（.ico，多尺寸）。

- hf86.ico、hf98.ico：键盘配置图标，取自 icons/ 下的彩色图标。
- ImeModeOn*.ico、ImeModeOff*.ico：任务栏输入指示器上的“中”“英”，
  浅色任务栏用深色字，深色任务栏用白色字（文件名带 Dark）。
用法：python3 tools/make_win_icons.py 输出目录
"""
import io
import sys
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = '/usr/share/fonts/opentype/noto/NotoSansCJK-Medium.ttc'
FONT_INDEX = 2  # Noto Sans CJK SC


def save_ico(frames, path):
    frames = sorted(frames, key=lambda im: im.width, reverse=True)
    frames[0].save(path, format='ICO', sizes=[(im.width, im.height) for im in frames], append_images=frames[1:])


def svg_icon(svg, path):
    sizes = [256, 64, 48, 40, 32, 24, 20, 16]
    frames = []
    for s in sizes:
        png = cairosvg.svg2png(url=str(svg), output_width=s, output_height=s)
        frames.append(Image.open(io.BytesIO(png)).convert('RGBA'))
    save_ico(frames, path)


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
    svg_icon(ROOT / 'icons' / 'haifengwubi86.svg', out / 'hf86.ico')
    svg_icon(ROOT / 'icons' / 'haifengwubi98.svg', out / 'hf98.ico')
    dark, light = (32, 32, 32, 255), (255, 255, 255, 255)
    glyph_icon('中', dark, out / 'ImeModeOn.ico')
    glyph_icon('英', dark, out / 'ImeModeOff.ico')
    glyph_icon('中', light, out / 'ImeModeOnDark.ico')
    glyph_icon('英', light, out / 'ImeModeOffDark.ico')


if __name__ == '__main__':
    main()
