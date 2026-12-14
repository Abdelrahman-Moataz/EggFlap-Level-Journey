#!/usr/bin/env python3
"""Draw the eight placeholder birds and write them as atlases.

These stand in for the real art while it is being drawn: one flat bird per
slot, all facing right, growing from a small goofy bird in slot 1 to a big
fiery one in slot 8. They exist so the flap cycle, the slots and the size
ladder can be seen and measured; the real sheets replace them file for file.

    python3 tool/birds/placeholders.py            # writes assets/birds/anim/

Each slot writes <id>.webp (the flap cycle in a grid) and <id>_still.webp (the
shop still). The cell size, the frame count and the layout are the same ones
the game reads in lib/game/sprites.dart, so a real sheet cut to this brief can
drop straight in.
"""
import os
import sys

from PIL import Image, ImageDraw

CELL = 192          # px per frame, the size the game draws from
SS = 4              # supersample, so the flat shapes get clean edges
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'birds', 'anim')

# slot: (frames, cols, draw scale, body, accent, name)
SLOTS = [
    ('bird_1', 6, 3, 0.78, (154, 215, 245), (240, 250, 255), 'Origami'),
    ('bird_2', 8, 4, 0.84, (143, 227, 176), (245, 255, 248), 'Paperwing'),
    ('bird_3', 8, 4, 0.90, (255, 209, 102), (255, 246, 224), 'Nightfold'),
    ('bird_4', 10, 5, 0.96, (255, 159, 67), (255, 244, 230), 'Owl'),
    ('bird_5', 10, 5, 1.02, (255, 122, 92), (255, 240, 235), 'Crag'),
    ('bird_6', 12, 4, 1.08, (232, 85, 109), (255, 238, 242), 'Stormbeak'),
    ('bird_7', 12, 4, 1.14, (214, 58, 47), (255, 236, 232), 'Cinder'),
    ('bird_8', 16, 4, 1.22, (176, 24, 24), (255, 176, 32), 'Dragon'),
]


def shade(c, f):
    if f >= 0:
        return tuple(int(v + (255 - v) * f) for v in c[:3])
    return tuple(int(v * (1 + f)) for v in c[:3])


def draw_bird(scale, body, accent, crest, phase):
    """One pose. phase 0..1 runs a whole flap: wings up, down, back up."""
    import math
    S = CELL * SS
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx = cy = S / 2
    u = S / CELL  # one cell pixel in supersampled pixels

    bw = 62 * scale * u
    bh = 54 * scale * u
    head_r = 22 * scale * u
    hx, hy = cx + 20 * scale * u, cy - 16 * scale * u

    outline = shade(body, -0.55)
    lw = max(2, int(2.4 * scale * u))

    # tail, behind everything
    d.polygon([(cx - bw * 0.42, cy), (cx - bw * 0.95, cy - 16 * scale * u),
               (cx - bw * 0.88, cy + 14 * scale * u)], fill=shade(body, -0.25),
              outline=outline, width=lw)

    # wings: a swept ellipse each, far one darker so the beat reads
    import math as _m
    ang = _m.cos(2 * _m.pi * phase)  # +1 down, -1 up
    wing_len = 54 * scale * u

    def wing(sh, a, colour, rx_scale=1.0, ry=10.0):
        rx = wing_len * 0.5 * rx_scale
        ry_px = ry * scale * u
        cxa = sh[0] + rx * _m.cos(a)
        cya = sh[1] + rx * _m.sin(a)
        pts = []
        for k in range(36):
            t = 2 * _m.pi * k / 36
            x = rx * _m.cos(t)
            y = ry_px * _m.sin(t)
            pts.append((cxa + x * _m.cos(a) - y * _m.sin(a),
                        cya + x * _m.sin(a) + y * _m.cos(a)))
        d.polygon(pts, fill=colour, outline=outline, width=lw)

    sweep = _m.radians(-118) + (ang + 1) * 0.5 * _m.radians(62)
    shoulder = (cx - 4 * scale * u, cy - 4 * scale * u)
    wing(shoulder, sweep, shade(body, -0.30), 1.0, 10.0)

    # body and belly
    d.ellipse([cx - bw / 2, cy - bh / 2, cx + bw / 2, cy + bh / 2],
              fill=body, outline=outline, width=lw)
    d.ellipse([cx - bw * 0.34, cy - bh * 0.02, cx + bw * 0.30, cy + bh * 0.42],
              fill=shade(body, 0.45))

    # head, eye, beak, all facing right
    d.ellipse([hx - head_r, hy - head_r, hx + head_r, hy + head_r],
              fill=body, outline=outline, width=lw)
    ex, ey = hx + head_r * 0.42, hy - head_r * 0.18
    d.ellipse([ex - 7 * u, ey - 7 * u, ex + 7 * u, ey + 7 * u], fill=(255, 255, 255))
    d.ellipse([ex - 3.2 * u, ey - 3.2 * u, ex + 3.2 * u, ey + 3.2 * u], fill=(32, 32, 40))
    d.polygon([(hx + head_r * 0.86, hy - 4 * u), (hx + head_r * 1.55, hy + 2 * u),
               (hx + head_r * 0.86, hy + 8 * u)], fill=(255, 166, 48), outline=outline, width=lw)

    if crest:
        d.polygon([(hx - 2 * u, hy - head_r * 0.9), (hx + 6 * u, hy - head_r * 1.7),
                   (hx + 14 * u, hy - head_r * 0.8)], fill=accent, outline=outline, width=lw)

    # near wing, lighter and a little shorter: the one the eye follows
    wing((shoulder[0] + 3 * scale * u, shoulder[1] + 5 * scale * u),
         sweep + _m.radians(8), shade(body, 0.14), 0.86, 9.0)

    # feet
    for fx in (-10, 10):
        d.line([(cx + fx * scale * u, cy + bh * 0.44),
                (cx + fx * scale * u, cy + bh * 0.62)], fill=outline, width=lw)

    return im.resize((CELL, CELL), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    for idx, (bid, frames, cols, scale, body, accent, name) in enumerate(SLOTS):
        rows = (frames + cols - 1) // cols
        atlas = Image.new('RGBA', (cols * CELL, rows * CELL), (0, 0, 0, 0))
        for i in range(frames):
            pose = draw_bird(scale, body, accent, crest=idx == 7, phase=i / frames)
            atlas.paste(pose, ((i % cols) * CELL, (i // cols) * CELL), pose)
        atlas.save(os.path.join(OUT, f'{bid}.webp'), 'WEBP', quality=92, method=6)
        # still: the pose with the wings widest, which reads best in the shop
        best = 0
        for i in range(frames):
            box = atlas.crop(((i % cols) * CELL, (i // cols) * CELL,
                              (i % cols) * CELL + CELL, (i // cols) * CELL + CELL)).getbbox()
            if box and (box[2] - box[0]) > (best and 0 or 0):
                best = i
        still = atlas.crop(((best % cols) * CELL, (best // cols) * CELL,
                            (best % cols) * CELL + CELL, (best // cols) * CELL + CELL))
        still.save(os.path.join(OUT, f'{bid}_still.webp'), 'WEBP', quality=92, method=6)
        print(f'{bid}: {frames} frames, {cols} cols, scale {scale}, {name}')


if __name__ == '__main__':
    sys.exit(main())
