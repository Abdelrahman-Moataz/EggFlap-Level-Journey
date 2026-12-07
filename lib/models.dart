import 'dart:math' as math;
import 'package:flutter/material.dart';

/// One of the three worlds of the level map. Each world has its own palette.
class WorldTheme {
  const WorldTheme({
    required this.name,
    required this.tagline,
    required this.skyTop,
    required this.skyBottom,
    required this.hill,
    required this.hillDark,
    required this.pipe,
    required this.pipeDark,
    required this.pipeLight,
    required this.ground,
    this.night = false,
  });

  final String name;
  final String tagline;
  final Color skyTop;
  final Color skyBottom;
  final Color hill;
  final Color hillDark;
  final Color pipe;
  final Color pipeDark;
  final Color pipeLight;
  final Color ground;
  final bool night;
}

const List<WorldTheme> kWorlds = [
  WorldTheme(
    name: 'Sunny Meadow',
    tagline: 'First flights',
    skyTop: Color(0xFF7DD3FC),
    skyBottom: Color(0xFF0EA5E9),
    hill: Color(0xFF38BDF8),
    hillDark: Color(0xFF0284C7),
    pipe: Color(0xFF22C55E),
    pipeDark: Color(0xFF15803D),
    pipeLight: Color(0xFF4ADE80),
    ground: Color(0xFF65A30D),
  ),
  WorldTheme(
    name: 'Sunset Canyon',
    tagline: 'Mind the rocks',
    skyTop: Color(0xFFFDBA74),
    skyBottom: Color(0xFFC2410C),
    hill: Color(0xFFF59E0B),
    hillDark: Color(0xFFB45309),
    pipe: Color(0xFFC2410C),
    pipeDark: Color(0xFF7C2D12),
    pipeLight: Color(0xFFEA580C),
    ground: Color(0xFF78350F),
  ),
  WorldTheme(
    name: 'Night Nebula',
    tagline: 'No gravity to help you',
    skyTop: Color(0xFF1E1B4B),
    skyBottom: Color(0xFF312E81),
    hill: Color(0xFF4338CA),
    hillDark: Color(0xFF312E81),
    pipe: Color(0xFFA855F7),
    pipeDark: Color(0xFF6B21A8),
    pipeLight: Color(0xFFD8B4FE),
    ground: Color(0xFF4C1D95),
    night: true,
  ),
];

/// Tuning for a single level. All distances are fractions of the screen,
/// so every phone feels the same.
class LevelConfig {
  const LevelConfig({
    required this.id,
    required this.world,
    required this.speed,
    required this.gap,
    required this.pipes,
    required this.spacing,
    required this.eggChance,
    required this.moving,
    required this.wind,
    this.daily = false,
    this.label = 'MEDIUM',
    this.idea = '',
  });

  final int id; // 1..30, or 0 for endless/daily
  final int world; // 1..3
  final double speed; // screen widths per second
  final double gap; // gap height as a fraction of screen height
  final int pipes; // pipes needed to clear the level
  final double spacing; // seconds between pipes
  final double eggChance;
  final double moving; // 0..1 how much pipes move up and down
  final double wind; // 0..1 strength of the wind in world 3
  final bool daily;
  final String label; // EASY / MEDIUM / HARD, shown to the player
  final String idea; // the one thing this level is about

  static const int totalLevels = 30;

  /// The three tiers are authored by hand, not derived from one formula.
  /// Each world has its own base speed, gap and spacing, and every level
  /// inside it takes one small step from the one before, so level 7 and
  /// level 8 feel like different levels instead of a few percent faster.
  factory LevelConfig.forLevel(int id) {
    final level = id.clamp(1, totalLevels);
    final world = math.min(3, ((level - 1) ~/ 10) + 1);
    final step = (level - 1) % 10; // 0..9 inside the world
    final t = step / 9.0;

    switch (world) {
      case 1: // EASY - teaches the game, no tricks
        return LevelConfig(
          id: level,
          world: 1,
          speed: 0.28 + 0.10 * t,
          gap: 0.34 - 0.04 * t,
          pipes: 5 + (step * 0.5).round(),
          spacing: 1.45 - 0.20 * t,
          eggChance: 0.90,
          moving: 0,
          wind: 0,
          label: 'EASY',
          idea: step == 0
              ? 'Tap to flap. That is the whole game.'
              : step < 4
                  ? 'Wide gaps, room to find your rhythm'
                  : 'A little quicker, still forgiving',
        );
      case 2: // MEDIUM - the pipes start moving
        return LevelConfig(
          id: level,
          world: 2,
          speed: 0.40 + 0.10 * t,
          gap: 0.28 - 0.04 * t,
          pipes: 8 + (step * 0.4).round(),
          spacing: 1.25 - 0.20 * t,
          eggChance: 0.80,
          moving: level >= 13 ? (0.35 + 0.45 * t) : 0,
          wind: level >= 19 ? 0.25 + 0.2 * t : 0,
          label: 'MEDIUM',
          idea: level < 13
              ? 'Tighter gaps, faster pipes'
              : level < 19
                  ? 'The pipes drift now - lead your flap'
                  : 'Wind starts pushing you around',
        );
      default: // HARD - everything at once
        final tightPair = level == 25 || level == 27;
        return LevelConfig(
          id: level,
          world: 3,
          speed: (level == 30 ? 0.68 : 0.52 + 0.10 * t),
          gap: (level == 30 ? 0.175 : (tightPair ? 0.19 : 0.22 - 0.04 * t)),
          pipes: level == 30 ? 15 : 10 + (step * 0.4).round(),
          spacing: (tightPair ? 0.80 : 1.05 - 0.20 * t),
          eggChance: 0.75,
          moving: 0.60 + 0.40 * t,
          wind: level >= 23 ? 0.30 + 0.50 * t : 0.2,
          label: 'HARD',
          idea: level == 30
              ? 'The last one: long, fast and narrow'
              : tightPair
                  ? 'Tight pairs - two pipes, almost no air'
                  : 'Drifting pipes and wind together',
        );
    }
  }

  /// Endless mode: fixed medium difficulty, no finish line.
  factory LevelConfig.endless() => const LevelConfig(
        id: 0,
        world: 2,
        speed: 0.60,
        gap: 0.27,
        pipes: 999999,
        spacing: 1.05,
        eggChance: 0.7,
        moving: 0.5,
        wind: 0,
      );

  /// Daily challenge: one seeded run, the same for everyone that day.
  factory LevelConfig.daily(int seed) {
    final r = math.Random(seed);
    final base = LevelConfig.forLevel(8 + r.nextInt(19));
    return LevelConfig(
      id: 0,
      world: base.world,
      speed: base.speed,
      gap: base.gap,
      pipes: 8,
      spacing: base.spacing,
      eggChance: 0.9,
      moving: base.moving,
      wind: base.wind,
      daily: true,
    );
  }

  WorldTheme get theme => kWorlds[(world - 1).clamp(0, 2)];
}

/// A flyable bird. The perk is a real gameplay difference, not just a skin.
class CharacterData {
  const CharacterData({
    required this.id,
    required this.name,
    required this.color,
    required this.price,
    required this.perk,
    required this.perkKey,
  });

  final String id;
  final String name;
  final Color color;
  final int price;
  final String perk;
  final String perkKey;
}

const List<CharacterData> kCharacters = [
  CharacterData(id: 'bird_1', name: 'Original', color: Color(0xFFFBBF24), price: 0, perk: 'Balanced flyer', perkKey: 'none'),
  CharacterData(id: 'bird_2', name: 'Bluey', color: Color(0xFF60A5FA), price: 60, perk: 'Falls 10% slower', perkKey: 'slowfall'),
  CharacterData(id: 'bird_3', name: 'Rosie', color: Color(0xFFF472B6), price: 150, perk: 'Stronger flap', perkKey: 'strongflap'),
  CharacterData(id: 'bird_4', name: 'Emerald', color: Color(0xFF34D399), price: 300, perk: 'Pulls nearby eggs', perkKey: 'magnet'),
  CharacterData(id: 'bird_5', name: 'Shadow', color: Color(0xFF64748B), price: 500, perk: '15% smaller hitbox', perkKey: 'small'),
];

class Perk {
  const Perk({this.gravity = 1, this.flap = 1, this.hitbox = 1, this.magnet = false});
  final double gravity;
  final double flap;
  final double hitbox;
  final bool magnet;

  static Perk forKey(String key) {
    switch (key) {
      case 'slowfall':
        return const Perk(gravity: 0.9);
      case 'strongflap':
        return const Perk(flap: 1.09);
      case 'magnet':
        return const Perk(magnet: true);
      case 'small':
        return const Perk(hitbox: 0.85);
      default:
        return const Perk();
    }
  }
}

/// Stable seed from a date string, so the daily challenge is the same for
/// everyone on the same day.
int dailySeedFor(String date) {
  var h = 2166136261;
  for (var i = 0; i < date.length; i++) {
    h ^= date.codeUnitAt(i);
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return h;
}

CharacterData characterById(String id) =>
    kCharacters.firstWhere((c) => c.id == id, orElse: () => kCharacters.first);

/// 1 star for finishing, 2 for half the eggs, 3 for all of them.
int starsFor({required int eggs, required int totalEggs}) {
  if (totalEggs > 0 && eggs >= totalEggs) return 3;
  if (eggs >= (totalEggs / 2).ceil()) return 2;
  return 1;
}
