import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eggquest/game/engine.dart';
import 'package:eggquest/game/painter.dart';
import 'package:eggquest/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('bird body frames', () async {
    const w = 390.0;
    const h = 844.0;
    final game = EggGame(
      level: LevelConfig.forLevel(3),
      character: kCharacters.first,
      perk: const Perk(),
      seed: 7,
    );
    game.resize(w, h);
    game.reset();
    game.flap();
    for (var i = 0; i < 60; i++) {
      if (game.birdY > game.height * 0.5) game.flap();
      game.update(1 / 60);
    }
    // One flap, sampled every two frames, cropped around the bird.
    for (var f = 0; f < 6; f++) {
      if (f == 0) game.flap();
      for (var k = 0; k < 2; k++) {
        game.update(1 / 60);
      }
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      GamePainter(game).paint(canvas, const Size(w, h));
      final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
      File('/tmp/birdpos-$f.txt').writeAsStringSync('${game.birdX * 390 / 400} ${game.birdY * 390 / 400}');
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/bird-$f.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    }
  });
}
