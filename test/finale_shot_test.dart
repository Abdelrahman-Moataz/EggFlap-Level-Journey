import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/game/engine.dart';
import 'package:eggquest/game/environments.dart';
import 'package:eggquest/game/sprites.dart';
import 'package:eggquest/models.dart';
import 'package:eggquest/game/painter.dart';

void main() {
  testWidgets('finale frame', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final fred = FontLoader('Fredoka')..addFont(rootBundle.load('assets/fonts/Fredoka.ttf'));
    await fred.load();
    final quick = FontLoader('Quicksand')..addFont(rootBundle.load('assets/fonts/Quicksand.ttf'));
    await quick.load();
    await tester.runAsync(() => BirdSprites.loadAll());
    final character = characterById('chick');
    final game = EggGame(
      level: LevelConfig.forLevel(kTotalLevels),
      character: character,
      perk: Perk.forKey(character.perkKey),
    );
    game.width = 390;
    game.height = 844;
    game.birdY = 844 * 0.5;
    final key = GlobalKey();
    Widget build() => MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 390,
              height: 844,
              child: CustomPaint(painter: GamePainter(game)),
            ),
          ),
        );
    await tester.pumpWidget(build());
    // Fly a while so there are pipes on screen to burst, keeping the bird
    // alive the way a good player would.
    game.phase = GamePhase.playing;
    for (var i = 0; i < 150; i++) {
      game.birdY = 844 * 0.45;
      game.vy = 0;
      game.update(1 / 60);
    }
    game.startFinale();
    final frames = int.parse(Platform.environment['FRAMES'] ?? '72');
    for (var i = 0; i < frames; i++) {
      game.update(1 / 60);
      await tester.pumpWidget(build());
      await tester.pump(const Duration(milliseconds: 16));
    }
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    final tag = Platform.environment['TAG'] ?? 'F';
    File('/tmp/fin$tag.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    File('/tmp/findbg.txt').writeAsStringSync('t=${game.finaleT} pipes=${game.pipes.length} particles=${game.particles.length} birdY=${game.birdY}');
  });
}
