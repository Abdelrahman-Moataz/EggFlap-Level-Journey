# The birds' art

## Where the art comes from

The eight birds are Bevouliin's free flappy-bird packs, downloaded from
OpenGameArt and packed for the game by `tool/birds/import_cc0.py`.

| slot | pack | frames | licence |
|------|------|--------|---------|
| 1 | blue | 8 | CC0 |
| 2 | green | 8 | OGA-BY 3.0 (also offered as CC0) |
| 3 | yellow | 4 | CC0 |
| 4 | punk | 2 | CC0 |
| 5 | hat | 4 | CC0 |
| 6 | hatbird | 2 | CC0 |
| 7 | redbee | 2 | CC0 |
| 8 | fatbird | 8 | OGA-BY 3.0 |
| 9-14 | grumpy, blue bat, dragon, fluffy bat, icy, gentleman | - | CC0 |
| 15 | chicken (Sultan; replaced the second bee, which read as a recolour of Cinder) | 4 | CC0 |
| 16 | nasour | 8 | CC0 |

The fluffy bat's cycle is three of its six frames played as a ping-pong
(1, 2, 3, 2): the pack's other extreme swept both wings down past the body and
read as a fin at the bird's side, so those frames are not used.

Author: bevouliin.com - https://bevouliin.com
Packs: https://opengameart.org/users/bevouliincom

The green and fat birds are OGA-BY 3.0, which asks for a visible credit and a
link. That credit is in the game: the home screen carries a "Bird sprites:
Bevouliin - OpenGameArt" line, and tapping it opens the about sheet, which
names the author and the licence and links to both sites
(`lib/widgets/about_sheet.dart`, `lib/brand.dart`). Keep it there.

## How a pack becomes a bird

1. Each frame of a pack is a full transparent PNG. The frames in a pack are not
   all the same canvas and the bird sits at a slightly different spot in each,
   so every frame is cropped with **one union box** for the whole cycle. The
   body then stays put and only the wings move.
2. The union box is scaled to a fixed height and centred in a cell as wide as
   the bird is, so a frame is still just a rect of the atlas. Every bird is
   drawn to the same height in the game, which is what makes the size ladder
   read: the slot's own `scale` in `lib/models.dart` is the step up.
3. `cols = ceil(sqrt(frames))`, rows below it, one atlas per bird at
   `assets/birds/anim/bird_N.webp`, plus `bird_N_still.webp` (frame 1) for the
   shop and the avatars.
4. Frame counts and cell sizes go in `_cycles` in `lib/game/sprites.dart`.
   Each bird keeps its own cycle length; the game never forces a common count.

## Timing

The game does not play frames per second. `Game.animPhase` advances by
wall-clock delta time, faster right after a tap:

    animPhase = (animPhase + dt * (1.9 + 2.0 * flapEnergy)) % 1.0

so the cycle is the same speed on any device and a pack with two frames reads
as a slow wing beat while an eight-frame pack reads as a full flap. The avatar
in the shop plays the same cycle once per tap.

## Re-importing

    python3 tool/birds/import_cc0.py <pack_dir> assets/birds/anim \
        bird_1:blue bird_2:green bird_3:yellow bird_4:punk \
        bird_5:hat bird_6:hatbird bird_7:redbee bird_8:fatbird

It prints the `_cycles` line for each bird; paste them into
`lib/game/sprites.dart`.
