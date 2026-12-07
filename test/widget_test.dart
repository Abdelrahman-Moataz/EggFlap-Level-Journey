// Simple smoke test for the game rules (no widgets needed).
import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/models.dart';

void main() {
  test('levels get harder', () {
    final first = LevelConfig.forLevel(1);
    final last = LevelConfig.forLevel(30);
    expect(last.speed, greaterThan(first.speed));
    expect(last.gap, lessThan(first.gap));
    expect(last.pipes, greaterThan(first.pipes));
  });

  test('stars follow the eggs', () {
    expect(starsFor(eggs: 0, totalEggs: 4), 1);
    expect(starsFor(eggs: 2, totalEggs: 4), 2);
    expect(starsFor(eggs: 4, totalEggs: 4), 3);
  });

  test('daily seed is stable', () {
    expect(dailySeedFor('2026-12-07'), dailySeedFor('2026-12-07'));
    expect(dailySeedFor('2026-12-07'), isNot(dailySeedFor('2026-12-08')));
  });
}
