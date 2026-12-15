import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/take_rotation.dart';

void main() {
  test('every cue walks its takes in order and never repeats one', () {
    final r = TakeRotation();
    for (final base in ['clear', 'egg', 'click', 'hit', 'kaser_01_start']) {
      final got = List.generate(9, (_) => r.next(base));
      expect(got, [1, 2, 3, 1, 2, 3, 1, 2, 3], reason: base);
      for (var i = 1; i < got.length; i++) {
        expect(got[i], isNot(got[i - 1]), reason: '$base repeated a take');
      }
    }
  });

  test('cues keep their own place', () {
    final r = TakeRotation();
    expect(r.next('clear'), 1);
    expect(r.next('egg'), 1);
    expect(r.next('clear'), 2);
    expect(r.next('egg'), 2);
    expect(r.next('clear'), 3);
    expect(r.next('egg'), 3);
    expect(r.next('clear'), 1);
  });
}
