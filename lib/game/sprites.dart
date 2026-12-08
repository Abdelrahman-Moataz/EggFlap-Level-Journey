import 'dart:ui' as ui;
import 'package:flutter/services.dart';

import '../models.dart';

/// The player bird, one set per character.
///
/// The Dragon was cut from the user's own art as a body plus a separate wing
/// pair, so its wings pivot on the shoulder. The other birds only have their
/// single cut-out, which is enough: the whole bird beats instead.
class BirdSprites {
  static final Map<String, ui.Image> _bodies = {};
  static final Map<String, ui.Image> _wingL = {};
  static final Map<String, ui.Image> _wingR = {};

  static ui.Image? body(String id) => _bodies[id];
  static ui.Image? wingLeft(String id) => _wingL[id];
  static ui.Image? wingRight(String id) => _wingR[id];

  /// Shoulder pivots of the Dragon's wings, in sprite pixels (441x288 source).
  static const double pivotLX = 131.5, pivotLY = 102.0;
  static const double pivotRX = 296.5, pivotRY = 90.0;

  /// Loads every bird once at launch, so switching one in the shop is instant
  /// and a run never starts without its art.
  static Future<void> loadAll() async {
    for (final c in kCharacters) {
      if (_bodies.containsKey(c.id)) continue;
      _bodies[c.id] = await _load(c.asset);
    }
    // The Dragon flies on its rig body, not the card art, so the wing joints
    // line up with the shoulders they were cut from.
    _bodies['bird_8'] = await _load('assets/birds/t8_body.png');
    _wingL['bird_8'] = await _load('assets/birds/t8_wingL.png');
    _wingR['bird_8'] = await _load('assets/birds/t8_wingR.png');
  }

  static Future<ui.Image> _load(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
