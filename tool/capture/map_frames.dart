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

/// Photographs the map at phone size, one frame per landing level, so the
/// shape of a place and the seam above and below it can be looked at.
void main() {
  // Run with `flutter test tool/capture/<file>.dart`; kept out of test/ so a
  // hanging shutdown in the harness cannot fail the suite.
  final levels = <int>[int.parse(Platform.environment['LV'] ?? '57')];
  final tag = Platform.environment['TAG'] ?? 'v13';

  testWidgets('map frames', (tester) async {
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
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;

    for (final lv in levels) {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Roboto'),
        home: RepaintBoundary(
          key: key,
          child: LevelMapScreen(
            key: ValueKey<int>(lv),
            state: AppState(SaveGame(highestLevel: lv)),
          ),
        ),
      ));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/map$lv-$tag.png').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('MAP $lv ${image.width}x${image.height}');
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
