import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/game/environments.dart';
import 'package:eggquest/models.dart';

void main() {
  test('the opening thirty levels have plain air', () {
    for (var level = 1; level <= 30; level++) {
      final c = LevelConfig.forLevel(level);
      expect(c.updraft, 0, reason: 'level $level updraft');
      expect(c.downdraft, 0, reason: 'level $level downdraft');
      expect(c.thermal, 0, reason: 'level $level thermal');
      expect(c.lightning, 0, reason: 'level $level lightning');
      expect(c.air, 1, reason: 'level $level air');
    }
  });

  test('every new chapter pushes the air its own way', () {
    final seen = <int, String>{};
    for (var chapter = 6; chapter < 16; chapter++) {
      final first = kChapters[chapter].firstLevel;
      final c = LevelConfig.forLevel(first);
      final force = [
        if (c.updraft > 0) 'up',
        if (c.downdraft > 0) 'down',
        if (c.thermal > 0) 'thermal',
        if (c.lightning > 0) 'lightning',
        if (c.air != 1) 'air${c.air > 1 ? ' heavy' : ' thin'}',
      ].join('+');
      expect(force, isNotEmpty, reason: 'chapter ${chapter + 1} has no force');
      seen[chapter] = force;
    }
    // No two places share the same set of forces, so each chapter reads as its
    // own weather instead of the last one repeated.
    expect(seen.values.toSet().length, seen.length);
  });

  test('a chapter gate pushes harder than its opener', () {
    for (var chapter = 6; chapter < 16; chapter++) {
      final open = LevelConfig.forLevel(kChapters[chapter].firstLevel);
      final gate = LevelConfig.forLevel(kChapters[chapter].lastLevel);
      final openSum = open.updraft + open.downdraft + open.thermal + open.lightning;
      final gateSum = gate.updraft + gate.downdraft + gate.thermal + gate.lightning;
      if (openSum == 0 && gateSum == 0) continue;
      expect(gateSum, greaterThan(openSum), reason: 'chapter ${chapter + 1}');
    }
  });

  test('the last level has everything at once', () {
    final c = LevelConfig.forLevel(130);
    expect(c.updraft, greaterThan(0));
    expect(c.downdraft, greaterThan(0));
    expect(c.lightning, greaterThan(0));
    expect(c.air, lessThan(1));
  });
}
