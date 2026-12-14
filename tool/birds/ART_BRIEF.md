# Bird art brief - EggQuest

What a bird needs to be, so it drops into the game and flies. Everything here
is measured from the code that reads it: `lib/game/sprites.dart` (atlas layout),
`lib/game/painter.dart` (how it is drawn) and `lib/game/engine.dart` (how the
cycle is timed).

## One file per bird

    assets/birds/anim/<id>.webp          the flap cycle, in a grid
    assets/birds/anim/<id>_still.webp    one pose for the shop and home card

`<id>` is `bird_1` .. `bird_8`. One image per bird, not one image per frame: the
whole cycle is a single decode and a single texture, and the painter picks a
cell from it. WebP with alpha, quality 92-94.

## Cell and canvas

- Cell: **192 x 192 px**, square, transparent.
- Grid: `cols = ceil(sqrt(frames))`, rows below it. `tool/birds/bird_art.py`
  writes it this way; the counts are read from `_cycles` in `sprites.dart`.
- The bird fills about **96% of the cell** on its widest frame. `bird_art.py`
  crops the whole cycle with one box, so the cell ends up tight: draw with
  margin, the tool takes it out.
- **Padding:** no frame may clip. The crop is the union of every frame in the
  cycle, so a wing that leaves the canvas on one pose is cut on that pose only
  and the rest of the cycle stays put - it looks like a glitch, not a flap.
  Keep at least 8 px of empty space around the widest pose, and keep the body
  centre within 2 px across frames: the body must not swim while the wing beats.
- Drawn size in play: the bird's cell is drawn 62-93 px tall on a phone
  (`2.55 * birdR * character.scale`), so 192 px is about 2x the phone pixels.

## The cycle

| slot | frames | notes |
| ---- | ------ | ----- |
| bird_1 | 6 | small goofy bird, the free starter |
| bird_2 | 8 | |
| bird_3 | 8 | |
| bird_4 | 10 | |
| bird_5 | 10 | |
| bird_6 | 12 | |
| bird_7 | 12 | |
| bird_8 | 16 | the big fiery one |

- Frame 0 is **wings up**. Halfway through the cycle the wings are **down**.
  The last frame lands next to frame 0, so the loop has no jump.
- Even frame counts only: an odd count puts the down-stroke in the middle of a
  frame and the cycle reads as a limp.
- Timing is not per frame. The engine advances one phase 0..1 at
  `1.9 + 2.0 * flapEnergy` cycles per second - about **0.53 s per cycle at
  rest**, **0.26 s right after a tap** - and the painter draws
  `floor(phase * frames)`. The cycle is on wall-clock time, so it looks the same
  on a phone that drops frames. Adding frames makes the beat smoother, never
  slower.

## Style

- Clean 2D cartoon, **thick dark outline** (~3 px at 192 px cell, one unbroken
  line around the whole silhouette), **flat fills**, **one shade** for depth.
- Side view, **facing right**. One big expressive eye, brow allowed.
- No gradients, no drop shadows, no outline glow. Transparent background.
- The bird must read at 45 px wide, which is the size it is seen at in play:
  if it needs a 200% zoom to make sense, it is too busy.

## Palette

One body colour, one shade (body darkened ~25%), one accent for beak/crest.
The ladder runs from cool and light to hot, so a player reads the upgrade in
the sky:

| slot | body | accent | character colour (UI) |
| ---- | ---- | ------ | --------------------- |
| bird_1 | #9AD7F5 pale sky | #F0FAFF | 0xFF9AD7F5 |
| bird_2 | #8FE3B0 mint | #F5FFF8 | 0xFF8FE3B0 |
| bird_3 | #FFD166 yellow | #FFF6E0 | 0xFFFFD166 |
| bird_4 | #FF9F43 orange | #FFF4E6 | 0xFFFF9F43 |
| bird_5 | #FF7A5C coral | #FFF0EB | 0xFFFF7A5C |
| bird_6 | #E8556D rose | #FFEEF2 | 0xFFE8556D |
| bird_7 | #D63A2F red | #FFECE8 | 0xFFD63A2F |
| bird_8 | #B01818 ember | #FFB020 flame | 0xFFB01818 |

Every bird is seen against the sky, from `#BDEBFF`-`#86D8E8` in daylight to a
near-black night sky, so avoid pale bodies without an outline and avoid pure
white fills. `character.color` is the UI accent (shop card, name, low-poly
fallback); set it to the body colour.

## Size ladder

`CharacterData.scale` is how big the bird draws: 0.78 on bird_1 up to 1.22 on
bird_8. It is deliberately modest - the bird must still fit a pipe gap. The
hitbox is **not** scaled: that belongs to the perk (`small`, `apex`), and a
bigger picture must not cost a wider crash.

## Making one

    python3 tool/birds/bird_art.py bird_8 8 192     # writes the atlas + still

Then set the frame count and columns for that bird in `_cycles`
(`lib/game/sprites.dart`) to match what the generator printed.
