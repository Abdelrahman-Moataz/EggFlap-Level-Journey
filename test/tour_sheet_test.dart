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
  testWidgets('whole tour as one sheet', (tester) async {
    // 'Quicksand' is not shipped as an asset, so the app falls back to the
    // platform font for it. In a test the fallback is the box-drawing test
    // font, which would put white blocks where the tagline text goes; load
    // Fredoka's glyphs under that family so the sheet reads like the game.
    final bytes = File('assets/fonts/Fredoka.ttf').readAsBytesSync();
    for (final family in const ['Fredoka', 'Quicksand']) {
      await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
    }
    const width = 390.0;
    final height = tourSheetHeight();
    tester.view.physicalSize = Size(width * 3, height * 3);
    tester.view.devicePixelRatio = 3.0;
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: SizedBox(
          width: width,
          height: height,
          child: TourSheet(state: AppState(SaveGame(highestLevel: 200))),
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final ratio = double.parse(Platform.environment['RATIO'] ?? '2');
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('/tmp/toursheet.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHEET ${image.width}x${image.height} logical ${width}x$height');
    // Tear the sheet down so the place pages' repeating animations stop and
    // the test can finish.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
