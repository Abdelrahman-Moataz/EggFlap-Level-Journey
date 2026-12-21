import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/game/painter.dart';
import 'package:eggquest/models.dart';

/// The size ladder is one rule for every bird. The blue bat is the single
/// exception, and it is meant to stay the single exception: this pins both
/// halves of that, so a later edit cannot quietly shrink or grow another bird.
void main() {
  test('only the blue bat takes a step down, and every other bird is untouched', () {
    for (final c in [...kCharacters, kNasour]) {
      final ladder = GamePainter.drawScaleFor(c.scale);
      final drawn = GamePainter.playScaleFor(c.id, c.scale);
      if (c.id == 'bird_10') {
        expect(drawn, closeTo(ladder * 0.90, 1e-9), reason: 'the blue bat draws a tenth smaller');
      } else {
        expect(drawn, ladder, reason: '${c.id} must draw exactly as it did before');
      }
    }
  });

  test('the ladder itself is unchanged', () {
    expect(GamePainter.drawScaleFor(0.78), 0.78);
    expect(GamePainter.drawScaleFor(1.0), 1.0);
    expect(GamePainter.drawScaleFor(1.70), closeTo(1.35, 1e-9));
  });
}
