"""Turn one downloaded bird pack into a candidate atlas for the aviary.

Same maths as import_cc0.py - one union box for the whole cycle, fixed height,
a cell as wide as the bird - plus the two things a candidate needs:

  * mirroring, so a bird that faces left in its pack faces right in this game;
  * a name of its own (bird_12_c1, bird_12_c2 ...) so two candidates can sit
    side by side in the build and be swapped by a query flag, without either
    one replacing the other's files.

Usage:
  python3 tool/birds/make_candidate.py <pack_dir> <out_dir> <out_id> [--flip]

  python3 tool/birds/make_candidate.py \
      "/tmp/packs/parakeet/Transparent PNG" assets/birds/anim bird_12_c1 --flip

Prints the line that goes into BirdSprites._cycles, in the same shape as the
other entries, so the atlas can be wired without guessing the numbers.
"""
import math
import os
import sys

from PIL import Image

CELL_H = 192
PAD = 0.94  # a hair more margin than the shipped birds: a candidate whose
            # wings never fold in still has to sit inside a 64px tile


def frames_of(folder):
    files = sorted(
        (f for f in os.listdir(folder) if f.lower().endswith('.png')),
        key=lambda f: int(''.join(c for c in f if c.isdigit()) or 0),
    )
    if not files:
        raise SystemExit(f'no PNG frames in {folder}')
    return [Image.open(os.path.join(folder, f)).convert('RGBA') for f in files]


def build(folder, out_dir, bid, flip):
    frames = frames_of(folder)
    if flip:
        frames = [f.transpose(Image.FLIP_LEFT_RIGHT) for f in frames]

    boxes = [f.getbbox() for f in frames if f.getbbox()]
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
    print(f"'{bid}': [{n}, {cols}, {w}, {CELL_H}],  // {os.path.basename(folder.rstrip('/'))}: union {cw}x{ch}")
    return n, cols, w, CELL_H


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if len(args) != 3:
        raise SystemExit(__doc__)
    flip = '--flip' in sys.argv
    build(args[0], args[1], args[2], flip)


if __name__ == '__main__':
    main()
