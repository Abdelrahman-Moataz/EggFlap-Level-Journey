import 'dart:ui' as ui;
import 'package:flutter/services.dart';

import '../models.dart';

/// A wing cut from the player's own art that pivots on its shoulder.
class WingRig {
  const WingRig(this.image, this.px, this.py,
      {required this.front, required this.dir});

  final ui.Image image;

  /// Shoulder pivot, in sprite pixels.
  final double px;
  final double py;

  /// Drawn in front of the body (near wing) or behind it (far wing).
  final bool front;

  /// +1 sweeps with the flap curve, -1 against it.
  final double dir;
}

/// The player bird, one set per character.
///
/// All eight fly on layers. The artist drew every bird as a body, a folded wing
/// on the shoulder, and a head-and-feet layer on top, so the wing sweeps about
/// its pivot while the rest of the bird holds still. The head layer uses
/// [WingRig.dir] 0 so it rides along unrotated.
class BirdSprites {
  static final Map<String, ui.Image> _bodies = {};
  static final Map<String, List<WingRig>> _rigs = {};

  static ui.Image? body(String id) => _bodies[id];
  static List<WingRig>? rig(String id) => _rigs[id];

  /// The birds that ship as three layers on one 372x300 canvas with the
  /// shoulder at (212,141) in every layer: back, then the wing on the pivot,
  /// then the head and feet on top.
  static const _layered = [
    'bird_1',
    'bird_2',
    'bird_3',
    'bird_4',
    'bird_5',
    'bird_6',
    'bird_7',
    'bird_8',
  ];

  static Future<void> _loadLayered(String id) async {
    _bodies[id] = await _load('assets/birds/${id}_back.webp');
    _rigs[id] = [
      WingRig(await _load('assets/birds/${id}_wing.webp'), 212, 141,
          front: true, dir: 1),
      WingRig(await _load('assets/birds/${id}_front.webp'), 212, 141,
          front: true, dir: 0),
    ];
  }

  /// Loads one bird. The player's own bird goes through here before the first
  /// frame so a run can start at once; the rest of the shop loads behind it.
  static Future<void> loadCharacter(String id) async {
    if (_layered.contains(id)) {
      if (_rigs.containsKey(id)) return;
      await _loadLayered(id);
      return;
    }
    if (_bodies.containsKey(id)) return;
    for (final c in kCharacters) {
      if (c.id == id) {
        _bodies[c.id] = await _load(c.asset);
        return;
      }
    }
  }

  /// Loads every bird, so switching one in the shop is instant and a run never
  /// starts without its art. Called after the first frame, never before it:
  /// the whole set is about a megabyte and it used to hold the boot screen up.
  static Future<void> loadAll() async {
    for (final c in kCharacters) {
      if (_bodies.containsKey(c.id)) continue;
      _bodies[c.id] = await _load(c.asset);
    }
    for (final id in _layered) {
      if (_rigs.containsKey(id)) continue;
      await _loadLayered(id);
    }
  }

  static Future<ui.Image> _load(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
