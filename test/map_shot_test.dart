import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eggquest/app_state.dart';
import 'package:eggquest/save_game.dart';
import 'package:eggquest/screens/level_map_screen.dart';

Future<void> shot(WidgetTester tester, Size size, String path) async {
  await tester.binding.setSurfaceSize(size);
  final save = SaveGame();
  save.highestLevel = 7;
  final key = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    home: RepaintBoundary(key: key, child: LevelMapScreen(state: AppState(save))),
  ));
  await tester.pump(const Duration(milliseconds: 400));
  final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final img = await boundary.toImage(pixelRatio: 1);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('map shots', (tester) async {
    await shot(tester, const Size(390, 844), '/tmp/map-phone.png');
  });
}
