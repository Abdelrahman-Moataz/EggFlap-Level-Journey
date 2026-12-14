"""Pack a bird's own PNG frames into one atlas for the game.

The frames in a pack are not all the same canvas, and the bird sits at a
slightly different spot in each, so every frame is cropped with one union box
for the whole cycle: the body stays put and only the wings move. The cropped
box is scaled to a fixed height and centred in a cell as wide as the bird is,
so the bird keeps its shape and a frame is still just a rect of the atlas
(see lib/game/sprites.dart). Fixed height is what makes the size ladder in the
game read: every bird is drawn to the same height, and the slot's own scale is
the step up.

Usage: python3 tool/birds/import_cc0.py <pack_dir> <out_dir> <slot:folder>...
       e.g. ... /tmp/cc0/cc0birds assets/birds/anim bird_1:blue bird_2:green
"""
import math
import os
import sys

from PIL import Image

CELL_H = 192
PAD = 0.97  # keep a hair of margin so the outline is never cut


def pack(folder, out_dir, bid):
    files = sorted(
        (f for f in os.listdir(folder) if f.lower().endswith('.png')),
        key=lambda f: int(''.join(c for c in f if c.isdigit()) or 0),
    )
    frames = [Image.open(os.path.join(folder, f)).convert('RGBA') for f in files]
    boxes = [f.getbbox() for f in frames]
    left = min(b[0] for b in boxes)
    top = min(b[1] for b in boxes)
    right = max(b[2] for b in boxes)
    bottom = max(b[3] for b in boxes)
    cw, ch = right - left, bottom - top
    h = round(CELL_H * PAD)
    w = max(1, round(h * cw / ch))

    cells = []
    for f in frames:
        crop = f.crop((left, top, right, bottom)).resize((w, h), Image.LANCZOS)
        cell = Image.new('RGBA', (w, CELL_H), (0, 0, 0, 0))
        cell.alpha_composite(crop, (0, (CELL_H - h) // 2))
        cells.append(cell)

    n = len(cells)
    cols = math.ceil(math.sqrt(n))
    rows = math.ceil(n / cols)
    atlas = Image.new('RGBA', (cols * w, rows * CELL_H), (0, 0, 0, 0))
    for i, cell in enumerate(cells):
        atlas.alpha_composite(cell, ((i % cols) * w, (i // cols) * CELL_H))

    os.makedirs(out_dir, exist_ok=True)
    atlas.save(os.path.join(out_dir, f'{bid}.webp'), 'WEBP', quality=94, method=6)
    cells[0].save(os.path.join(out_dir, f'{bid}_still.webp'), 'WEBP', quality=94, method=6)
    return n, cols, w, CELL_H, cw, ch


def main():
    src, out = sys.argv[1], sys.argv[2]
    for spec in sys.argv[3:]:
        bid, folder = spec.split(':')
        n, cols, w, h, cw, ch = pack(os.path.join(src, folder), out, bid)
        print(f"'{bid}': [{n}, {cols}, {w}, {h}],  // {folder}: union {cw}x{ch}")


if __name__ == '__main__':
    main()
