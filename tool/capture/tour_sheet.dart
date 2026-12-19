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
  // Run with `flutter test tool/capture/<file>.dart`; kept out of test/ so a
  // hanging shutdown in the harness cannot fail the suite.
  testWidgets('whole tour as one sheet', (tester) async {
    final fonts = <String, String>{
      'Fredoka': 'assets/fonts/Fredoka.ttf',
      // 'Quicksand' ships no asset, so the app falls back to the platform
      // font for it; in a test that fallback draws boxes, so give it a real
      // face. Same for the default family and the icon font.
      'Quicksand': 'assets/fonts/Fredoka.ttf',
      'Roboto': '/tmp/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      'MaterialIcons': '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    };
    for (final e in fonts.entries) {
      final bytes = File(e.value).readAsBytesSync();
      await (FontLoader(e.key)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
    }
    const width = 390.0;
    final height = tourSheetHeight();
    tester.view.physicalSize = Size(width * 3, height * 3);
    tester.view.devicePixelRatio = 3.0;
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Roboto'),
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
