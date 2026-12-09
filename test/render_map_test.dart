import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/app_state.dart';
import 'package:eggquest/models.dart';
import 'package:eggquest/save_game.dart';
import 'package:eggquest/screens/game_screen.dart';

void main() {
  final lv = int.parse(Platform.environment['LV'] ?? '60');
  testWidgets('render level $lv', (tester) async {
    for (final e in const {'Fredoka': 'assets/fonts/Fredoka.ttf', 'Quicksand': 'assets/fonts/Quicksand.ttf'}.entries) {
      final bytes = File(e.value).readAsBytesSync();
      await (FontLoader(e.key)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
    }
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: GameScreen(state: AppState(SaveGame(highestLevel: lv)), level: LevelConfig.forLevel(lv), levelId: lv),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    await tester.tapAt(const Offset(195, 422));
    final frames = int.parse(Platform.environment['FRAMES'] ?? '40');
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final tag = Platform.environment['TAG'] ?? '';
    File('/tmp/lv$lv$tag.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}
