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
/// Origami flies on the three wing states the player supplied. Crag and
/// Paperwing fly on a body plus wing layers cut from his line-up art, so the
/// wings beat instead of the whole bird squashing. The Dragon keeps the rig it
/// was cut with. The rest are still one cut-out each.
class BirdSprites {
  static final Map<String, ui.Image> _bodies = {};
  static final Map<String, List<WingRig>> _rigs = {};
  static final Map<String, List<ui.Image>> _frames = {};

  static ui.Image? body(String id) => _bodies[id];
  static List<WingRig>? rig(String id) => _rigs[id];
  static List<ui.Image>? frames(String id) => _frames[id];

  /// Art that was cut facing left, which the painter mirrors.
  static bool facesLeft(String id) => id == 'bird_8';

  /// Loads every bird once at launch, so switching one in the shop is instant
  /// and a run never starts without its art.
  static Future<void> loadAll() async {
    for (final c in kCharacters) {
      if (_bodies.containsKey(c.id)) continue;
      _bodies[c.id] = await _load(c.asset);
    }

    // Origami: wings closed, partly open, fully open - cut from the player's
    // own three-pose sheet, cycled as the flap.
    _frames['bird_1'] = [
      await _load('assets/birds/bird_1_a.png'),
      await _load('assets/birds/bird_1_b.png'),
      await _load('assets/birds/bird_1_c.png'),
    ];

    // Paperwing: both blades sit behind the body.
    _bodies['bird_2'] = await _load('assets/birds/bird_2_body.png');
    _rigs['bird_2'] = [
      WingRig(await _load('assets/birds/bird_2_wL.png'), 42, 48, front: false, dir: -1),
      WingRig(await _load('assets/birds/bird_2_wU.png'), 62, 40, front: false, dir: 1),
    ];

    // Crag: one wing behind the body, one in front of it.
    _bodies['bird_5'] = await _load('assets/birds/bird_5_body.png');
    _rigs['bird_5'] = [
      WingRig(await _load('assets/birds/bird_5_wL.png'), 130, 74, front: false, dir: -1),
      WingRig(await _load('assets/birds/bird_5_wR.png'), 176, 84, front: true, dir: 1),
    ];

    // Stormbeak: the two wing blades sit behind the body, like Paperwing's.
    _bodies['bird_6'] = await _load('assets/birds/bird_6_body.png');
    _rigs['bird_6'] = [
      WingRig(await _load('assets/birds/bird_6_wU.png'), 90, 42,
          front: false, dir: 1),
      WingRig(await _load('assets/birds/bird_6_wL.png'), 86, 60,
          front: false, dir: -1),
    ];

    // Cinder: one wing fin on the near side of the body.
    _bodies['bird_7'] = await _load('assets/birds/bird_7_body.png');
    _rigs['bird_7'] = [
      WingRig(await _load('assets/birds/bird_7_wR.png'), 100, 76,
          front: true, dir: 1),
    ];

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

    // The Dragon flies on its rig body, not the card art, so the wing joints
    // line up with the shoulders they were cut from.
    _bodies['bird_8'] = await _load('assets/birds/t8_body.png');
    _rigs['bird_8'] = [
      WingRig(await _load('assets/birds/t8_wingL.png'), 131.5, 102.0, front: false, dir: -1),
      WingRig(await _load('assets/birds/t8_wingR.png'), 296.5, 90.0, front: true, dir: 1),
    ];
  }

  static Future<ui.Image> _load(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
