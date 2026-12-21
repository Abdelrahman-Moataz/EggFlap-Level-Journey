import 'dart:ui' as ui;
import 'package:flutter/services.dart';

import '../models.dart';

/// One bird's flap cycle.
///
/// A bird flies from frames instead of a rigged wing: the whole cycle lives in
/// one atlas image, which means one decode, one texture and no per-frame load
/// when the bird changes. Every cell is cut to the bird's own shape, so a cell
/// is as wide as the bird is and always the same height: the height is what
/// the size ladder is drawn on, and the width follows the art.
class BirdAnim {
  const BirdAnim({
    required this.atlas,
    required this.frames,
    required this.cols,
    required this.cellW,
    required this.cellH,
  });

  final ui.Image atlas;
  final int frames;
  final int cols;
  final double cellW;
  final double cellH;

  /// Width over height of one cell, so a frame keeps its shape when drawn.
  double get aspect => cellW / cellH;

  /// The source rect of frame [i].
  ui.Rect rect(int i) => ui.Rect.fromLTWH(
        (i % cols) * cellW,
        (i ~/ cols) * cellH,
        cellW,
        cellH,
      );

  /// The largest rect of this bird's shape that fits inside [size], centred.
  ui.Rect fit(ui.Size size) {
    var w = size.width;
    var h = w / aspect;
    if (h > size.height) {
      h = size.height;
      w = h * aspect;
    }
    return ui.Rect.fromLTWH((size.width - w) / 2, (size.height - h) / 2, w, h);
  }
}

/// The birds whose body keeps moving when they are standing still: the dragon,
/// Jade, Grumpy and the fluffy bat. Their packs are flap cycles, so at rest
/// they were a still picture; these four get a slow breath of their own (see
/// [IdleBody] and the play painter). Every other bird draws exactly as before.
const Set<String> kIdleBirds = {'bird_8', 'bird_9', 'bird_11', 'bird_12'};

/// Birds whose pack only has two frames, so the body carries the wing beat and
/// the flap reads as motion instead of two stills (see GamePainter).
const Set<String> kPumpedFlap = {'bird_19'};

/// The creatures that guard the tour, one per boss: a worm out of the ground, a
/// spider, a square monster, a skull, a blob, a bug, Fluffy, a horned imp, a
/// mushroom, a jellyfish, a cube, a shade, a cyclops and the thing on the last
/// level. Every one of them faces the same way: left. They are bosses, not birds, so they are not in [kCharacters] and never
/// appear in the aviary. Every one of them is drawn facing left, the opposite
/// way to the birds.
const List<String> kBossCreatures = [
  'boss_worm',
  'boss_spider',
  'boss_box',
  'boss_skull',
  'boss_blob',
  'boss_bug',
  'boss_fluffy',
  'boss_imp',
  'boss_shroom',
  'boss_jelly',
  'boss_cube',
  'boss_dark',
  'boss_cyclops',
  'boss_spike',
];

/// The birds the player can fly, and the art they fly on.
class BirdSprites {
  /// frames, atlas columns, cell width and height in pixels - cut from each
  /// bird's own pack by tool/birds/import_cc0.py (see ART_BRIEF.md).
  static const Map<String, List<int>> _cycles = {
    'bird_1': [8, 3, 276, 192],
    'bird_2': [8, 3, 191, 192],
    'bird_3': [4, 2, 238, 192],
    'bird_4': [2, 2, 210, 192],
    'bird_5': [4, 2, 235, 192],
    'bird_6': [2, 2, 202, 192],
    'bird_7': [2, 2, 256, 192],
    'bird_8': [8, 3, 228, 192],
    'bird_9': [8, 3, 237, 192],
    'bird_10': [2, 2, 229, 192],
    'bird_11': [4, 2, 257, 192],
    'bird_12': [4, 2, 325, 192],
    'bird_13': [9, 3, 226, 192],
    'bird_14': [9, 3, 288, 192],
    'bird_15': [4, 2, 237, 192],
    'bird_16': [8, 3, 215, 192],
    'bird_17': [17, 5, 260, 192],
    'bird_18': [6, 3, 141, 192],
    'bird_19': [2, 2, 248, 192],
    'boss_worm': [8, 3, 146, 192],
    'boss_spider': [1, 1, 269, 192],
    'boss_box': [2, 2, 149, 192],
    'boss_skull': [2, 2, 165, 192],
    'boss_blob': [8, 3, 237, 192],
    'boss_bug': [6, 3, 155, 192],
    'boss_fluffy': [4, 2, 325, 192],
    'boss_imp': [2, 2, 159, 192],
    'boss_shroom': [12, 4, 178, 192],
    'boss_jelly': [13, 4, 184, 192],
    'boss_cube': [16, 4, 260, 192],
    'boss_dark': [2, 2, 221, 192],
    'boss_cyclops': [2, 2, 161, 192],
    'boss_spike': [2, 2, 176, 192],
  };

  static final Map<String, BirdAnim> _anims = {};

  /// The flap cycle of [id], or null before it has loaded.
  static BirdAnim? anim(String id) => _anims[id];

  /// True once [id]'s art is in memory.
  static bool ready(String id) => _anims.containsKey(id);

  /// Loads one bird. The player's own bird goes through here before the first
  /// frame so a run can start at once; the rest of the shop loads behind it.
  static Future<void> loadCharacter(String id) async {
    if (_anims.containsKey(id)) return;
    final spec = _cycles[id];
    if (spec == null) return;
    final atlas = await _load('assets/birds/anim/$id.webp');
    _anims[id] = BirdAnim(
      atlas: atlas,
      frames: spec[0],
      cols: spec[1],
      cellW: spec[2].toDouble(),
      cellH: spec[3].toDouble(),
    );
  }

  /// Loads every bird, so switching one in the shop is instant and a run never
  /// starts without its art. Called after the first frame, never before it:
  /// the whole set is under a megabyte and it used to hold the boot screen up.
  static Future<void> loadAll() async {
    final ids = [for (final c in kCharacters) c.id];
    // Nasour is not in the shop, so he is not in kCharacters; his own mode
    // still needs his cycle for the opening screen.
    ids.add('bird_16');
    // The boss creatures are not in the aviary, but a boss level draws them,
    // so their cycles load with everything else instead of mid-fight.
    ids.addAll(kBossCreatures);
    for (var i = 0; i < ids.length; i++) {
      if (_anims.containsKey(ids[i])) continue;
      await loadCharacter(ids[i]);
      // One decode per turn of the event loop, with a short breath between
      // them: sixteen atlas decodes back to back used to land as one long task
      // on the main thread, in the first seconds of the first run.
      await Future<void>.delayed(const Duration(milliseconds: 45));
    }
  }

  static Future<ui.Image> _load(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
