# Two notes for whoever picks this up next (2026-12-21)

Written after 1.2.4 (400 levels) shipped. Neither is a decision, both are context.

## 1. The gust hazard: an idea, not built

A weather event that pushes the bird instead of killing it. The sketch:

- Wind enters from one side, telegraphed before it lands: dust and grass lean, then a
  visible band of streaks crosses the screen at a fixed height.
- Inside the band the bird's vertical speed is nudged by a constant, not by a random
  jolt, so a player who is already holding a rhythm keeps it and only has to correct.
- Strength scales with chapter, never enough to close the gap between two pipes: the
  band can add drift, it can never make a passable gap impassable.
- One or two gusts per level at most, placed in the wide-open stretches, never on the
  approach to a pipe mouth.
- It should read as part of a place, not a global modifier: sandstorm in the desert
  chapters, monsoon in the coast, nothing in the deep dark.

Not built because the 400 build needs a verdict from a real phone first. The question
to settle before writing any of it: does the second half already feel like a climb
without another moving part?

## 2. The capture harness limitation: map screenshots

The map and the chapter rail could not be photographed scrolled in headless Chrome:

- puppeteer drag, mouse wheel, and rail taps all no-op on that canvas;
- the live 200-level build behaves identically, so it is the harness, not the build;
- what did work: a save seeded in localStorage under `flutter.eggquest.save.v2`
  opens the map at the saved `highestLevel`, and `page.mouse.click` on real buttons
  (home intro, LEVELS) does work.

So the map opens wherever the save says, and only the initial view is capturable.
For shots of a crossing or a far chapter reached from the rail, either:

- use `tool/capture/map_frames.dart`, which renders map frames offline, or
- take them on a real device.

Do not spend another session on synthetic drag events; that path is exhausted.
