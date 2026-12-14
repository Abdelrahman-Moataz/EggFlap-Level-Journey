#!/usr/bin/env python3
"""Draw a bird for EggQuest in the style the player asked for.

Clean 2D cartoon: thick dark outline, flat fills with one shade for depth, side
view facing right, one big expressive eye, a clear up-and-down wing cycle, no
gradients, no drop shadows, transparent background.

    python3 tool/birds/bird_art.py bird_8 16 192

The silhouette is one mask, so the outline is one unbroken dark line around the
whole bird instead of a seam where two shapes meet. Every frame is the same
bird with the wing rotated about its shoulder, so a cycle has no wobble.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

SS = 4  # supersample factor


def rotate(pts, ang, ox, oy):
    c, s = math.cos(ang), math.sin(ang)
    return [(ox + x * c - y * s, oy + x * s + y * c) for (x, y) in pts]


def mask_from(draw_fn, size):
    im = Image.new('L', (size, size), 0)
    draw_fn(ImageDraw.Draw(im))
    return np.array(im) > 127


def ring(mask, w):
    """The band just outside a mask: the outline."""
    grown = ndi.binary_dilation(mask, ndi.generate_binary_structure(2, 1), iterations=w)
    return grown & ~mask


def paint(img, mask, colour):
    a = np.array(img)
    a[mask] = colour + (255,)
    return Image.fromarray(a, 'RGBA')


# The bird's palette: one body colour, one shade for depth, an ember accent.
EMBER = dict(
    body=(214, 58, 44),
    shade=(163, 32, 26),
    light=(240, 96, 72),
    ink=(42, 21, 18),
    beak=(246, 158, 34),
    beak_low=(198, 108, 20),
    flame=(255, 176, 32),
    flame_hot=(255, 224, 120),
    eye_white=(255, 252, 246),
    pupil=(28, 22, 24),
)


def draw_frame(phase, palette, scale, crest, cell):
    S = cell * SS
    u = S / cell
    cx, cy = S * 0.48, S * 0.54
    sc = scale * u

    # --- geometry, in cell pixels scaled up
    body_rx, body_ry = 34 * sc, 30 * sc
    head_r = 22 * sc
    head = (cx + 26 * sc, cy - 24 * sc)

    ang = -math.cos(2 * math.pi * phase)         # frame 0 is wings up
    sweep = math.radians(-74) + (ang + 1) * 0.5 * math.radians(104)
    shoulder = (cx - 10 * sc, cy - 20 * sc)
    wing_len = 60 * sc

    # wing: a feathered leaf pointing away from the shoulder
    wing_local = [
        (6, -12), (-8, -18), (-26, -21), (-44, -19), (-35, -12), (-54, -9),
        (-41, -3), (-58, 2), (-40, 6), (-50, 13), (-30, 12), (-14, 12), (6, 9),
    ]
    wing_pts = rotate([(x * sc * 0.92, y * sc * 0.92) for (x, y) in wing_local],
                      sweep, shoulder[0], shoulder[1])

    # tail: three pointed feathers behind
    tail = [(cx - body_rx * 0.6, cy - 6 * sc), (cx - body_rx * 1.55, cy - 22 * sc),
            (cx - body_rx * 1.30, cy - 6 * sc), (cx - body_rx * 1.75, cy + 2 * sc),
            (cx - body_rx * 1.20, cy + 10 * sc), (cx - body_rx * 0.6, cy + 14 * sc)]

    crest_pts = []
    if crest:
        base = (head[0] - 4 * sc, head[1] - head_r * 0.86)
        for i, (dx, h, w, lean) in enumerate([(-8, 26, 5.5, -7), (2, 40, 6.5, -12)]):
            x0 = base[0] + dx * sc
            crest_pts.append([
                (x0 - w * sc, base[1] + 3 * sc),
                (x0 - w * 0.5 * sc, base[1] - h * 0.55 * sc),
                (x0 + lean * sc * 0.5, base[1] - h * sc),
                (x0 + w * 0.9 * sc, base[1] - h * 0.45 * sc),
                (x0 + w * sc, base[1] + 3 * sc),
            ])

    # --- masks
    body_m = mask_from(lambda d: (
        d.ellipse([cx - body_rx, cy - body_ry, cx + body_rx, cy + body_ry], fill=255),
        d.ellipse([head[0] - head_r, head[1] - head_r, head[0] + head_r, head[1] + head_r], fill=255),
        d.polygon(tail, fill=255),
        [d.polygon(c, fill=255) for c in crest_pts],
    ), S)
    wing_m = mask_from(lambda d: d.polygon(wing_pts, fill=255), S)
    all_m = body_m | wing_m

    ink = palette['ink']
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    # outline: the band outside the silhouette, plus a hair inside so the line
    # stays crisp when the frame is scaled down
    w = max(2, int(round(3.1 * sc / u)))
    band = ndi.binary_dilation(all_m, ndi.generate_binary_structure(2, 1), iterations=w) & ~all_m
    img = paint(img, band, ink)

    # body fill and the one shade for depth
    img = paint(img, body_m & ~wing_m, palette['body'])
    shade_m = mask_from(lambda d: d.ellipse(
        [cx - body_rx * 1.02, cy + body_ry * 0.05, cx + body_rx * 0.92, cy + body_ry * 1.05], fill=255), S)
    img = paint(img, shade_m & body_m & ~wing_m, palette['shade'])

    # wing on top of the body: one shade darker, its own unbroken outline so it
    # reads as a wing lying over the body rather than a patch of shading
    img = paint(img, ring(wing_m, max(2, w)) & ~wing_m, ink)
    img = paint(img, wing_m, palette['shade'])
    # lit leading edge, one flat stripe along the top of the wing
    lead = rotate([(x * sc * 0.92, y * sc * 0.92) for (x, y) in
                   [(6, -12), (-8, -18), (-26, -21), (-44, -19), (-35, -12), (-20, -9), (4, -4)]],
                  sweep, shoulder[0], shoulder[1])
    lead_m = mask_from(lambda d: d.polygon(lead, fill=255), S)
    img = paint(img, lead_m & wing_m, palette['light'])

    # head: big expressive eye, brow, beak
    eye = (head[0] + head_r * 0.30, head[1] - head_r * 0.12)
    eye_r = head_r * 0.44
    img = paint(img, mask_from(lambda d: d.ellipse(
        [eye[0] - eye_r, eye[1] - eye_r, eye[0] + eye_r, eye[1] + eye_r], fill=255), S), palette['eye_white'])
    pr = eye_r * 0.56
    pupil = (eye[0] + eye_r * 0.18, eye[1] + eye_r * 0.06)
    img = paint(img, mask_from(lambda d: d.ellipse(
        [pupil[0] - pr, pupil[1] - pr, pupil[0] + pr, pupil[1] + pr], fill=255), S), palette['pupil'])
    gl = eye_r * 0.20
    img = paint(img, mask_from(lambda d: d.ellipse(
        [pupil[0] - pr * 0.55 - gl, pupil[1] - pr * 0.55 - gl,
         pupil[0] - pr * 0.55 + gl, pupil[1] - pr * 0.55 + gl], fill=255), S), palette['eye_white'])
    # brow: one angled bar gives the bird its attitude
    brow = [(eye[0] - eye_r * 1.15, eye[1] - eye_r * 1.05),
            (eye[0] + eye_r * 0.95, eye[1] - eye_r * 1.45),
            (eye[0] + eye_r * 1.00, eye[1] - eye_r * 1.05),
            (eye[0] - eye_r * 1.05, eye[1] - eye_r * 0.72)]
    img = paint(img, mask_from(lambda d: d.polygon(brow, fill=255), S) & body_m, ink)

    beak = [(head[0] + head_r * 0.62, head[1] + head_r * 0.05),
            (head[0] + head_r * 1.42, head[1] + head_r * 0.30),
            (head[0] + head_r * 0.62, head[1] + head_r * 0.52)]
    beak_m = mask_from(lambda d: d.polygon(beak, fill=255), S)
    img = paint(img, ring(beak_m, max(2, w // 2)), ink)
    img = paint(img, beak_m, palette['beak'])
    low = mask_from(lambda d: d.polygon(
        [beak[0], beak[1], (beak[2][0] + beak[1][0]) / 2, (beak[2][1] + beak[1][1]) / 2], fill=255), S)
    img = paint(img, low & beak_m, palette['beak_low'])

    # flame crest: hot tips over the orange tongues
    for i, c in enumerate(crest_pts):
        m = mask_from(lambda d, c=c: d.polygon(c, fill=255), S)
        img = paint(img, m & ~ring(all_m, 1), palette['flame'])
        inner = mask_from(lambda d, c=c: d.polygon(
            [(c[1][0], c[1][1]), (c[2][0], c[2][1]), (c[3][0], c[3][1])], fill=255), S)
        img = paint(img, inner & m, palette['flame_hot'])

    # feet, tucked under the body
    for fx in (-0.30, 0.06):
        px = cx + fx * body_rx * 2
        foot = [(px, cy + body_ry * 0.82), (px + 6 * sc, cy + body_ry * 1.16),
                (px - 4 * sc, cy + body_ry * 1.16)]
        fm = mask_from(lambda d, f=foot: d.polygon(f, fill=255), S)
        img = paint(img, ring(fm, max(2, w // 2)) | fm, ink)

    return img.resize((cell, cell), Image.LANCZOS)


def build(bid, frames, cell, palette, scale, crest, out_dir):
    cols = int(math.ceil(math.sqrt(frames)))
    rows = int(math.ceil(frames / cols))
    atlas = Image.new('RGBA', (cols * cell, rows * cell), (0, 0, 0, 0))

    # Every frame is drawn at the same scale on the same canvas, then the whole
    # cycle is cropped with one box and fitted to the cell: the bird fills the
    # cell with no wasted margin, and it does not shift between frames, which is
    # what would make the animation jitter.
    raw = [draw_frame(i / frames, palette, scale, crest, cell) for i in range(frames)]
    pad = int(cell * SS * 0.45)
    boxes = []
    for im in raw:
        big = Image.new('RGBA', (im.width + 2 * pad, im.height + 2 * pad), (0, 0, 0, 0))
        big.paste(im, (pad, pad), im)
        boxes.append((big, big.getbbox()))
    x0 = min(b[0] for _, b in boxes)
    y0 = min(b[1] for _, b in boxes)
    x1 = max(b[2] for _, b in boxes)
    y1 = max(b[3] for _, b in boxes)
    side = max(x1 - x0, y1 - y0)
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    crop = (mx - side / 2, my - side / 2, mx + side / 2, my + side / 2)

    best, best_w = 0, -1
    for i, (big, _) in enumerate(boxes):
        pose = big.crop(crop).resize((cell, cell), Image.LANCZOS)
        atlas.paste(pose, ((i % cols) * cell, (i // cols) * cell), pose)
        box = pose.getbbox()
        if box and (box[2] - box[0]) > best_w:
            best, best_w = i, box[2] - box[0]
    os.makedirs(out_dir, exist_ok=True)
    atlas.save(os.path.join(out_dir, f'{bid}.webp'), 'WEBP', quality=94, method=6)
    still = atlas.crop(((best % cols) * cell, (best // cols) * cell,
                        (best % cols) * cell + cell, (best // cols) * cell + cell))
    still.save(os.path.join(out_dir, f'{bid}_still.webp'), 'WEBP', quality=94, method=6)
    print(f'{bid}: {frames} frames, {cols} cols, cell {cell}, atlas {atlas.size}')
    return atlas, cols, cell, frames


# The ladder: one body colour, one shade, one accent, growing from a small
# goofy bird to a big fiery one. Sizes match CharacterData.scale in models.dart.
SLOTS = {
    'bird_1': dict(body=(154, 215, 245), shade=(112, 176, 212), light=(206, 238, 255),
                   beak=(246, 158, 34), beak_low=(198, 108, 20), flame=(240, 250, 255),
                   flame_hot=(255, 255, 255), frames=6, scale=0.78, crest=False, eye=1.06),
    'bird_2': dict(body=(143, 227, 176), shade=(96, 186, 134), light=(205, 248, 222),
                   beak=(246, 158, 34), beak_low=(198, 108, 20), flame=(245, 255, 248),
                   flame_hot=(255, 255, 255), frames=8, scale=0.84, crest=False, eye=1.04),
    'bird_3': dict(body=(255, 209, 102), shade=(214, 163, 54), light=(255, 238, 180),
                   beak=(246, 158, 34), beak_low=(198, 108, 20), flame=(255, 246, 224),
                   flame_hot=(255, 255, 255), frames=8, scale=0.90, crest=False, eye=1.02),
    'bird_4': dict(body=(255, 159, 67), shade=(212, 116, 38), light=(255, 208, 150),
                   beak=(246, 158, 34), beak_low=(198, 108, 20), flame=(255, 244, 230),
                   flame_hot=(255, 255, 255), frames=10, scale=0.96, crest=False, eye=1.0),
    'bird_5': dict(body=(255, 122, 92), shade=(208, 84, 62), light=(255, 186, 166),
                   beak=(246, 158, 34), beak_low=(198, 108, 20), flame=(255, 240, 235),
                   flame_hot=(255, 255, 255), frames=10, scale=1.02, crest=False, eye=0.98),
    'bird_6': dict(body=(232, 85, 109), shade=(186, 54, 78), light=(250, 160, 178),
                   beak=(246, 158, 34), beak_low=(198, 108, 20), flame=(255, 238, 242),
                   flame_hot=(255, 255, 255), frames=12, scale=1.08, crest=True, eye=0.96),
    'bird_7': dict(body=(214, 58, 47), shade=(163, 32, 26), light=(240, 122, 104),
                   beak=(246, 158, 34), beak_low=(198, 108, 20), flame=(255, 176, 32),
                   flame_hot=(255, 224, 120), frames=12, scale=1.14, crest=True, eye=0.94),
    'bird_8': dict(body=(176, 24, 24), shade=(126, 16, 18), light=(224, 76, 60),
                   beak=(246, 158, 34), beak_low=(198, 108, 20), flame=(255, 176, 32),
                   flame_hot=(255, 224, 120), frames=8, scale=1.22, crest=True, eye=0.92),
}


def make_slot(bid, out):
    cfg = dict(cfg=SLOTS[bid])
    spec = cfg['cfg']
    palette = dict(EMBER)
    for k in ('body', 'shade', 'light', 'beak', 'beak_low', 'flame', 'flame_hot'):
        palette[k] = spec[k]
    return build(bid, spec['frames'], 192, palette, 1.28 * spec['eye'],
                 spec['crest'], out)


if __name__ == '__main__':
    bid = sys.argv[1] if len(sys.argv) > 1 else 'bird_8'
    frames = int(sys.argv[2]) if len(sys.argv) > 2 else 16
    cell = int(sys.argv[3]) if len(sys.argv) > 3 else 192
    out = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'birds', 'anim')
    atlas, cols, cell, frames = build(bid, frames, cell, EMBER, 1.28, True, out)
    # filmstrip for review
    strip = Image.new('RGB', (frames * 96, 96), (86, 178, 232))
    for i in range(frames):
        c = atlas.crop(((i % cols) * cell, (i // cols) * cell,
                        (i % cols) * cell + cell, (i // cols) * cell + cell)).resize((96, 96), Image.LANCZOS)
        strip.paste(c, (i * 96, 0), c)
    strip.save('/tmp/birds/preview/art_strip.png')
    print('strip written')
