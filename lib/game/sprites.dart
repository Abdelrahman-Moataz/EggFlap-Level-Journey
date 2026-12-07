import 'dart:ui' as ui;
import 'package:flutter/services.dart';

/// The player bird, cut from the user's own reference art: one body and a
/// separate wing pair per side, so the wings pivot on the shoulder instead of
/// the whole sprite being scaled.
class BirdSprites {
  static ui.Image? body;
  static ui.Image? wingL;
  static ui.Image? wingR;
  static bool get ready => body != null && wingL != null && wingR != null;

  /// Shoulder pivots, in sprite pixels (441x288 source).
  static const double pivotLX = 131.5, pivotLY = 102.0;
  static const double pivotRX = 296.5, pivotRY = 90.0;

  static Future<void> load() async {
    body = await _load('assets/birds/t8_body.png');
    wingL = await _load('assets/birds/t8_wingL.png');
    wingR = await _load('assets/birds/t8_wingR.png');
  }

  static Future<ui.Image> _load(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
