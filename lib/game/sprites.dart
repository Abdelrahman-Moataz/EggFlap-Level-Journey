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

  /// Loads every bird once at launch, so switching one in the shop is instant
  /// and a run never starts without its art.
  static Future<void> loadAll() async {
    for (final c in kCharacters) {
      if (_bodies.containsKey(c.id)) continue;
      _bodies[c.id] = await _load(c.asset);
    }

    // The six redrawn birds ship as three layers on one 372x300 canvas with
    // the shoulder at (212,141) in every layer, so there is no offset maths:
    // back, then the wing on the pivot, then the head and feet on top.
    for (final id in const [
      'bird_1',
      'bird_2',
      'bird_5',
      'bird_6',
      'bird_7',
      'bird_8',
    ]) {
      _bodies[id] = await _load('assets/birds/${id}_back.png');
      _rigs[id] = [
        WingRig(await _load('assets/birds/${id}_wing.png'), 212, 141,
            front: true, dir: 1),
        WingRig(await _load('assets/birds/${id}_front.png'), 212, 141,
            front: true, dir: 0),
      ];
    }

    // Owl and the dark bird, drawn by the artist: torso, one folded wing on
    // the shoulder, then head and feet on top. The head layer rides along
    // unrotated (dir 0) so the wing sweeps under it.
    _bodies['bird_4'] = await _load('assets/birds/bird_4_back.png');
    _rigs['bird_4'] = [
      WingRig(await _load('assets/birds/bird_4_wing.png'), 212, 141,
          front: true, dir: 1),
      WingRig(await _load('assets/birds/bird_4_front.png'), 212, 141,
          front: true, dir: 0),
    ];

    _bodies['bird_3'] = await _load('assets/birds/bird_3_back.png');
    _rigs['bird_3'] = [
      WingRig(await _load('assets/birds/bird_3_wing.png'), 212, 141,
          front: true, dir: 1),
      WingRig(await _load('assets/birds/bird_3_front.png'), 212, 141,
          front: true, dir: 0),
    ];
  }

  static Future<ui.Image> _load(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
