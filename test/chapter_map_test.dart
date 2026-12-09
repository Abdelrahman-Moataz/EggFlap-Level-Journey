import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/app_state.dart';
import 'package:eggquest/save_game.dart';
import 'package:eggquest/screens/level_map_screen.dart';
import 'package:eggquest/widgets/chapter_rail.dart';

void main() {
  testWidgets('opens on the last unlocked chapter', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: LevelMapScreen(state: AppState(SaveGame(highestLevel: 75))),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(PageView), findsOneWidget);
    expect(find.byType(ChapterRail), findsOneWidget);
    // Level 75 sits in chapter 11, Jungle Falls.
    expect(find.textContaining('CHAPTER 11 OF 16'), findsOneWidget);
    expect(find.textContaining('JUNGLE FALLS'), findsOneWidget);
  });

  testWidgets('a fresh save opens on the first place', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: LevelMapScreen(state: AppState(SaveGame(highestLevel: 1))),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('CHAPTER 1 OF 16'), findsOneWidget);
    expect(find.textContaining('SPRING BLOOM'), findsOneWidget);
  });

  testWidgets('the rail jumps to another place', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: LevelMapScreen(state: AppState(SaveGame(highestLevel: 75))),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    final rail = find.byType(ChapterRail);
    expect(rail, findsOneWidget);
    // The last dot in the rail is the sixteenth place.
    final dots = find.descendant(of: rail, matching: find.byType(GestureDetector));
    expect(dots, findsNWidgets(16));
    await tester.tap(dots.last);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.textContaining('CHAPTER 16 OF 16'), findsOneWidget);
    expect(find.textContaining('THE EGGSTAR'), findsOneWidget);
  });
}
