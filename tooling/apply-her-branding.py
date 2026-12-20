#!/usr/bin/env python3
from pathlib import Path
import re
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / 'tooling' / 'fork-icon.png'
RES = ROOT / 'app' / 'android' / 'app' / 'src' / 'main' / 'res'
src = Image.open(SRC).convert('RGBA')

def square(size):
    return src.resize((size, size), Image.LANCZOS)

def round_icon(size):
    img = square(size)
    scale = 4
    mask = Image.new('L', (size * scale, size * scale), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size * scale - 1, size * scale - 1), fill=255)
    mask = mask.resize((size, size), Image.LANCZOS)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out

def foreground(size):
    img = round_icon(int(size * 0.72))
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    off = (size - img.width) // 2
    out.alpha_composite(img, (off, off))
    return out

sizes = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
for density, factor in sizes.items():
    directory = RES / f'mipmap-{density}'
    if not directory.is_dir():
        continue
    legacy = int(48 * factor)
    fg = int(108 * factor)
    sq = square(legacy)
    rnd = round_icon(legacy)
    fgimg = foreground(fg)
    for path in directory.glob('ic_launcher*.png'):
        name = path.name
        if 'foreground' in name:
            fgimg.save(path)
        elif 'round' in name:
            rnd.save(path)
        else:
            sq.save(path)

for path in (RES / 'mipmap-anydpi-v26').glob('ic_launcher*.xml'):
    text = path.read_text(encoding='utf-8')
    text = re.sub(r'\s*<monochrome[^>]*/>', '', text)
    path.write_text(text, encoding='utf-8')
