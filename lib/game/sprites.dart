import 'dart:ui' as ui;
import 'package:flutter/services.dart';

import '../models.dart';

/// One bird's flap cycle.
///
/// Every bird the player can fly was drawn by the player as a row of poses, so
/// it flies from frames instead of a rigged wing: the whole cycle lives in one
/// atlas image, which means one decode, one texture and no per-frame load when
/// the bird changes. All cells are the same square, so a frame is a rect.
class BirdAnim {
  const BirdAnim({
    required this.atlas,
    required this.frames,
    required this.cols,
    required this.cell,
  });

  final ui.Image atlas;
  final int frames;
  final int cols;
  final double cell;

  /// The source rect of frame [i].
  ui.Rect rect(int i) => ui.Rect.fromLTWH(
        (i % cols) * cell,
        (i ~/ cols) * cell,
        cell,
        cell,
      );
}

/// The birds the player can fly, and the art they fly on.
class BirdSprites {
  /// frames, atlas columns, cell size in pixels - cut from the player's own
  /// sheets by tools/birds (see the README).
  static const Map<String, List<int>> _cycles = {
    'bird_1': [6, 3, 192],
    'bird_2': [8, 4, 192],
    'bird_3': [8, 4, 192],
    'bird_4': [10, 5, 192],
    'bird_5': [10, 5, 192],
    'bird_6': [12, 4, 192],
    'bird_7': [12, 4, 192],
    'bird_8': [8, 3, 192],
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
      cell: spec[2].toDouble(),
    );
  }

  /// Loads every bird, so switching one in the shop is instant and a run never
  /// starts without its art. Called after the first frame, never before it:
  /// the whole set is under a megabyte and it used to hold the boot screen up.
  static Future<void> loadAll() async {
    for (final c in kCharacters) {
      if (_anims.containsKey(c.id)) continue;
      await loadCharacter(c.id);
    }
  }

  static Future<ui.Image> _load(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
