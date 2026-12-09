import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/models.dart';
import 'package:eggquest/game/environments.dart';

void main() {
  test('the tour is 130 levels over 16 chapters', () {
    expect(kTotalLevels, 130);
    expect(kChapters.length, 16);
    expect(kChapters.first.firstLevel, 1);
    expect(kChapters.last.lastLevel, 130);
    // chapters tile the run with no gap and no overlap
    for (var i = 1; i < kChapters.length; i++) {
      expect(kChapters[i].firstLevel, kChapters[i - 1].lastLevel + 1);
    }
    // every level lands in a real place
    for (var l = 1; l <= kTotalLevels; l++) {
      final env = environmentFor(l);
      expect(kEnvironments.contains(env), isTrue);
    }
  });

  test('the opening thirty are untouched', () {
    expect(LevelConfig.forLevel(1).speed, closeTo(0.28, 1e-9));
    expect(LevelConfig.forLevel(30).pipes, 22);
    expect(LevelConfig.forLevel(30).gap, closeTo(0.175, 1e-9));
  });

  test('the long run climbs without a wall', () {
    // each chapter gate is harder than the level before it, and the next
    // chapter opens easier than that gate, then climbs past it again.
    for (var c = 6; c < kChapters.length; c++) {
      final chapter = kChapters[c];
      final gate = LevelConfig.forLevel(chapter.lastLevel);
      final opener = LevelConfig.forLevel(chapter.firstLevel);
      expect(opener.speed, lessThan(gate.speed));
      expect(opener.gap, greaterThan(gate.gap));
      if (c + 1 < kChapters.length) {
        final next = LevelConfig.forLevel(kChapters[c + 1].firstLevel);
        expect(next.speed, lessThan(gate.speed), reason: 'chapter ${c + 2} opens with a breath');
        expect(next.speed, greaterThan(opener.speed));
      }
      // nothing inside a chapter goes backwards
      for (var l = chapter.firstLevel + 1; l <= chapter.lastLevel; l++) {
        expect(LevelConfig.forLevel(l).speed, greaterThan(LevelConfig.forLevel(l - 1).speed));
      }
    }
    final finish = LevelConfig.forLevel(130);
    expect(finish.speed, greaterThan(0.9));
    expect(finish.gap, lessThan(0.16));
    expect(finish.pipes, greaterThanOrEqualTo(28));
  });
}
