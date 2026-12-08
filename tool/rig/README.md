# Sprite rig

Rebuilds the player bird from the reference cutout in `assets/birds/../..` source art.

- `march.py` - marching squares + arc-length smoothing for a clean silhouette contour.
- `build3.py` - cuts the bird on the art's own outline, splits wings along the art's
  line work (each wing forced to one connected piece), fills the shoulder the wing
  vacates with the body's own art, and writes `t8_body.png`, `t8_wingL.png`,
  `t8_wingR.png`.
- `final_build.py` - sweeps -35..+35 degrees counting holes and detached pieces on the
  saved files, picks the smallest shoulder fill that passes, renders the 3x stills and
  the 30 fps clip, and installs the three sprites into the game.
- `render3.py` - re-renders stills and the clip from the current sprites.

Source cutout: `/downloads/birds/t8_dragon.png` (441x288). Pivots come out of
`build3.py` and go into `lib/game/sprites.dart`.
