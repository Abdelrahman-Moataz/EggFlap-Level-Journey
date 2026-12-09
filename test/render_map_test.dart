import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/app_state.dart';
import 'package:eggquest/save_game.dart';
import 'package:eggquest/screens/level_map_screen.dart';

void main() {
  testWidgets('render the map', (tester) async {
    for (final e in const {'Fredoka': 'assets/fonts/Fredoka.ttf', 'Quicksand': 'assets/fonts/Quicksand.ttf'}.entries) {
      final bytes = File(e.value).readAsBytesSync();
      final loader = FontLoader(e.key)..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    final key = GlobalKey();
    final save = SaveGame(highestLevel: 45);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(key: key, child: LevelMapScreen(state: AppState(save))),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('/tmp/map130.png').writeAsBytesSync(data!.buffer.asUint8List());
    expect(data.lengthInBytes, greaterThan(1000));
  });
}
