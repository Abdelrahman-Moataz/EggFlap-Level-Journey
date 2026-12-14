import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/game/engine.dart';
import 'package:eggquest/models.dart';

/// The Aviary says each bird flies differently. These tests fly them and check
/// the numbers, so a perk that is only a label fails here.
EggGame _game(CharacterData c) {
  final g = EggGame(
    level: LevelConfig.forLevel(3),
    character: c,
    perk: Perk.forKey(c.perkKey),
  );
  g.resize(400, 800);
  return g;
}

/// The climb a tap gives, measured on the engine itself.
double _flapRise(CharacterData c) {
  final g = _game(c);
  g.flap();
  return g.vy;
}

/// How hard the bird falls: the velocity one frame after being at rest.
double _fallStep(CharacterData c) {
  final g = _game(c);
  g.phase = GamePhase.playing;
  g.vy = 0;
  g.update(1 / 60);
  return g.vy;
}

/// True when the bird dies with a pipe edge this far to its right.
bool _diesAt(CharacterData c, double gapToPipe) {
  final g = _game(c);
  g.phase = GamePhase.playing;
  g.pipes.add(Pipe(
    x: g.birdX + gapToPipe,
    base: g.birdY + 100,
    gap: 100,
    amp: 0,
    phase: 0,
    oscSpeed: 0,
    hasEgg: false,
    eggY: 0,
    eggBob: 0,
  ));
  g.update(0.0001);
  return g.phase == GamePhase.dead;
}

/// How far the egg moves toward the bird over a few frames. Zero without a
/// magnet, because an egg only drifts on its own bob, not in its own field.
double _eggPull(CharacterData c) {
  final g = _game(c);
  g.phase = GamePhase.playing;
  g.birdY = 320;
  g.pipes.add(Pipe(
    x: g.birdX + 70,
    base: 100,
    gap: 440,
    amp: 0,
    phase: 0,
    oscSpeed: 0,
    hasEgg: true,
    eggY: g.birdY + 55,
    eggBob: 0,
  ));
  final pipe = g.pipes.first;
  final before = pipe.eggY;
  for (var i = 0; i < 10; i++) {
    g.birdY = 320;
    g.update(1 / 60);
  }
  return before - pipe.eggY;
}

void main() {
  final base = kCharacters.first;

  test('every bird flies, and its perk is a real number in the physics', () {
    final rows = <String>[];
    for (final c in kCharacters) {
      final p = Perk.forKey(c.perkKey);
      final flap = _flapRise(c);
      final fall = _fallStep(c);
      final baseFlap = _flapRise(base);
      final baseFall = _fallStep(base);
      final flapRatio = flap / baseFlap;
      final fallRatio = fall / baseFall;
      rows.add('${c.id.padRight(6)} ${c.name.padRight(10)} '
          'perk=${c.perkKey.padRight(10)} '
          'flap x${flapRatio.toStringAsFixed(3)} (card ${p.flap}) '
          'fall x${fallRatio.toStringAsFixed(3)} (card ${p.gravity})');
      expect(flapRatio, closeTo(p.flap, 0.02), reason: '${c.name} flap');
      expect(fallRatio, closeTo(p.gravity, 0.02), reason: '${c.name} fall');
    }
    // ignore: avoid_print
    print(rows.join('\n'));
  });

  test('the smaller hitbox is smaller on screen, not just on the card', () {
    // 19 units off the pipe edge: the normal hitbox reaches it, the small one
    // does not.
    final normal = ['bird_1', 'bird_2', 'bird_3', 'bird_4', 'bird_6', 'bird_7'];
    for (final c in kCharacters) {
      final dies = _diesAt(c, 19);
      // ignore: avoid_print
      print('${c.id} ${c.name.padRight(10)} hitbox=${Perk.forKey(c.perkKey).hitbox} '
          'dies at 19 units: $dies');
      expect(dies, normal.contains(c.id), reason: '${c.name} hitbox');
    }
  });

  test('only the magnet birds pull an egg that would otherwise sit still', () {
    for (final c in kCharacters) {
      final magnet = Perk.forKey(c.perkKey).magnet;
      final pull = _eggPull(c);
      // ignore: avoid_print
      print('${c.id} ${c.name.padRight(10)} magnet=$magnet egg moved ${pull.toStringAsFixed(1)} units');
      if (magnet) {
        expect(pull, greaterThan(5), reason: '${c.name} magnet');
      } else {
        expect(pull, 0, reason: '${c.name} has no magnet');
      }
    }
  });
}
