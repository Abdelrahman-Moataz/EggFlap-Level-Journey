import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/game/engine.dart';
import 'package:eggquest/models.dart';

/// The Aviary says each bird flies differently. These tests fly them and check
/// the numbers, so a perk that is only a label fails here. Each bird gets its
/// own mechanism, so each one is measured on its own terms.
EggGame _game(CharacterData c) {
  final g = EggGame(
    level: LevelConfig.forLevel(3),
    character: c,
    perk: Perk.forKey(c.perkKey),
  );
  g.resize(400, 800);
  return g;
}

double _flapRise(CharacterData c) {
  final g = _game(c);
  g.flap();
  return g.vy;
}

double _fallStep(CharacterData c) {
  final g = _game(c);
  g.phase = GamePhase.playing;
  g.vy = 0;
  g.update(1 / 60);
  return g.vy;
}

/// Dies with a pipe edge this far to its right?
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


/// Dies on the second crash in the same run? Used to tell a smaller hitbox
/// apart from Cinder's one-time save: the save is spent, the hitbox is not.
bool _diesOnSecondHit(CharacterData c, double gapToPipe) {
  final g = _game(c);
  g.phase = GamePhase.playing;
  for (var hit = 0; hit < 2; hit++) {
    g.pipes.clear();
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
  }
  return g.phase == GamePhase.dead;
}

/// How far a magnet drags an egg toward the bird in ten frames.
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

/// True when an egg this far from the bird is taken.
bool _takesEggAt(CharacterData c, double distance) {
  final g = _game(c);
  g.phase = GamePhase.playing;
  g.birdY = 320;
  g.pipes.add(Pipe(
    x: g.birdX + distance - 27,
    base: 60,
    gap: 520,
    amp: 0,
    phase: 0,
    oscSpeed: 0,
    hasEgg: true,
    eggY: 320,
    eggBob: 0,
  ));
  g.update(0.0001);
  return g.pipes.first.eggTaken;
}

/// How far the pipes travel in ten frames.
double _pipeTravel(CharacterData c) {
  final g = _game(c);
  g.phase = GamePhase.playing;
  g.pipes.add(Pipe(
    x: 1200,
    base: 100,
    gap: 300,
    amp: 0,
    phase: 0,
    oscSpeed: 0,
    hasEgg: false,
    eggY: 0,
    eggBob: 0,
  ));
  final before = g.pipes.first.x;
  for (var i = 0; i < 10; i++) {
    g.birdY = 320;
    g.update(1 / 60);
  }
  return before - g.pipes.first.x;
}

void main() {
  final base = kCharacters.first;

  test('every bird has its own mechanism, and no two share one', () {
    final keys = kCharacters.map((c) => c.perkKey).toSet();
    expect(keys.length, kCharacters.length, reason: 'two birds share a perk key');
    for (final c in kCharacters) {
      final p = Perk.forKey(c.perkKey);
      final live = [
        if (p.gravity != 1) 'gravity',
        if (p.flap != 1) 'flap',
        if (p.hitbox != 1) 'hitbox',
        if (p.magnet) 'magnet',
        if (p.eggReach != 1) 'eggReach',
        if (p.pipeSpeed != 1) 'pipeSpeed',
        if (p.shield) 'shield',
        if (p.eggValue != 0) 'eggValue',
      ];
      expect(live.length, 1, reason: '${c.name} changes ${live.length} mechanisms: $live');
    }
    // ignore: avoid_print
    print(kCharacters
        .map((c) => '${c.name.padRight(10)} ${c.perkKey.padRight(10)} ${c.perk}')
        .join('\n'));
  });

  test('the physics numbers on the card are the numbers the engine flies', () {
    final baseFlap = _flapRise(base);
    final baseFall = _fallStep(base);
    final baseTravel = _pipeTravel(base);
    for (final c in kCharacters) {
      final p = Perk.forKey(c.perkKey);
      final flap = _flapRise(c) / baseFlap;
      final fall = _fallStep(c) / baseFall;
      final travel = _pipeTravel(c) / baseTravel;
      expect(flap, closeTo(p.flap, 0.02), reason: '${c.name} flap');
      expect(fall, closeTo(p.gravity, 0.02), reason: '${c.name} fall');
      expect(travel, closeTo(p.pipeSpeed, 0.02), reason: '${c.name} pipe speed');
      // ignore: avoid_print
      print('${c.name.padRight(10)} flap x${flap.toStringAsFixed(3)} '
          'fall x${fall.toStringAsFixed(3)} pipes x${travel.toStringAsFixed(3)}');
    }
  });

  test('only Crag carries the smaller hitbox', () {
    for (final c in kCharacters) {
      final p = Perk.forKey(c.perkKey);
      // Second hit, so Cinder's one-time save is out of the way.
      final dies = _diesOnSecondHit(c, 19);
      // ignore: avoid_print
      print('${c.name.padRight(10)} hitbox ${p.hitbox} dies at 19 units: $dies');
      expect(dies, p.hitbox == 1, reason: '${c.name} hitbox');
    }
  });

  test('only Owl drags eggs, and only Origami reaches further', () {
    for (final c in kCharacters) {
      final p = Perk.forKey(c.perkKey);
      final pull = _eggPull(c);
      final farEgg = _takesEggAt(c, 48);
      // ignore: avoid_print
      print('${c.name.padRight(10)} magnet=${p.magnet} egg moved ${pull.toStringAsFixed(1)} '
          'reach=${p.eggReach} takes an egg at 48 units: $farEgg');
      expect(pull > 5, p.magnet, reason: '${c.name} magnet');
      expect(farEgg, p.eggReach > 1, reason: '${c.name} reach');
    }
  });

  test('Cinder survives exactly one crash, and Dragon takes one more per egg', () {
    // The crash.
    for (final c in kCharacters) {
      final p = Perk.forKey(c.perkKey);
      // Close enough that every hitbox hits, so this measures the save alone.
      final first = _diesAt(c, 5);
      // ignore: avoid_print
      print('${c.name.padRight(10)} survives the first crash: ${!first} (shield ${p.shield})');
      expect(first, !p.shield, reason: '${c.name} shield');
    }

    // Cinder's second crash, in the same run, is a crash like any other.
    final g = _game(kCharacters.firstWhere((c) => c.perkKey == 'shield'));
    g.phase = GamePhase.playing;
    for (var hit = 0; hit < 2; hit++) {
      g.pipes.clear();
      g.pipes.add(Pipe(
        x: g.birdX + 19,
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
    }
    expect(g.phase, GamePhase.dead, reason: 'the save should be spent');

    // The egg's worth.
    for (final c in kCharacters) {
      final p = Perk.forKey(c.perkKey);
      final e = _game(c);
      e.phase = GamePhase.playing;
      e.birdY = 320;
      e.pipes.add(Pipe(
        x: e.birdX - 27,
        base: 60,
        gap: 520,
        amp: 0,
        phase: 0,
        oscSpeed: 0,
        hasEgg: true,
        eggY: 320,
        eggBob: 0,
      ));
      e.update(0.0001);
      // ignore: avoid_print
      print('${c.name.padRight(10)} one egg pays ${e.eggs} (extra ${p.eggValue})');
      expect(e.eggs, 1 + p.eggValue, reason: '${c.name} egg value');
    }
  });
}
