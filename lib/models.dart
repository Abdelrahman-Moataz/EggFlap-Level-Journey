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
/// Pipe skips. The save starts with one free skip; every
/// [kLevelsPerFreeSkip] levels cleared earns another; once the free ones are
/// gone a skip costs [kSkipEggCost] eggs, about one level's takings.
const int kSkipEggCost = 20;
const int kLevelsPerFreeSkip = 5;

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
  /// Pipes per level rise with the level itself: 7 on level 1, one more every
  /// two levels, capped at 22 so a run stays a phone-sized run.
  static int pipesFor(int level) =>
      math.min(22, 7 + ((level - 1) * 0.5).round());

  /// Pipes stay still through the easy levels and start moving at level 11,
  /// the first medium level: a quarter of the way at 11, full movement at 24.
  static double movingFor(int level) =>
      level <= 10 ? 0 : (0.25 + 0.75 * ((level - 11) / 13)).clamp(0.0, 1.0);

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
          pipes: pipesFor(level),
          spacing: 1.45 - 0.20 * t,
          eggChance: 0.90,
          moving: movingFor(level),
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
          pipes: pipesFor(level),
          spacing: 1.25 - 0.20 * t,
          eggChance: 0.80,
          moving: movingFor(level),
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
          gap: level == 30 ? 0.175 : (tightPair ? 0.19 : 0.22 - 0.04 * t),
          pipes: pipesFor(level),
          spacing: tightPair ? 0.80 : 1.05 - 0.20 * t,
          eggChance: 0.75,
          moving: movingFor(level),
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
    required this.asset,
    required this.price,
    required this.perk,
    required this.perkKey,
  });

  final String id;
  final String name;
  final Color color;
  final String asset;
  final int price;
  final String perk;
  final String perkKey;
}

/// The ladder: paper flyers first, then the heavier birds. Each bird's art is
/// cropped from the player's own reference sheets into assets/birds/.
const List<CharacterData> kCharacters = [
  CharacterData(id: 'bird_1', name: 'Origami', color: Color(0xFF38BDF8), asset: 'assets/birds/bird_1.png', price: 0, perk: 'Balanced flyer', perkKey: 'none'),
  CharacterData(id: 'bird_2', name: 'Paperwing', color: Color(0xFF22D3EE), asset: 'assets/birds/bird_2.png', price: 50, perk: 'Falls 10% slower', perkKey: 'slowfall'),
  CharacterData(id: 'bird_3', name: 'Nightfold', color: Color(0xFF334155), asset: 'assets/birds/bird_3.png', price: 120, perk: 'Stronger flap', perkKey: 'strongflap'),
  CharacterData(id: 'bird_4', name: 'Owl', color: Color(0xFFB45309), asset: 'assets/birds/bird_4.png', price: 220, perk: 'Pulls nearby eggs', perkKey: 'magnet'),
  CharacterData(id: 'bird_5', name: 'Crag', color: Color(0xFF64748B), asset: 'assets/birds/bird_5.png', price: 350, perk: '15% smaller hitbox', perkKey: 'small'),
  CharacterData(id: 'bird_6', name: 'Stormbeak', color: Color(0xFF475569), asset: 'assets/birds/bird_6.png', price: 550, perk: 'Falls 13% slower', perkKey: 'glide'),
  CharacterData(id: 'bird_7', name: 'Cinder', color: Color(0xFFEA580C), asset: 'assets/birds/bird_7.png', price: 800, perk: 'Stronger flap, +16%', perkKey: 'blaze'),
  CharacterData(id: 'bird_8', name: 'Dragon', color: Color(0xFFDC2626), asset: 'assets/birds/bird_8.png', price: 1200, perk: 'Pulls eggs, tiny hitbox', perkKey: 'apex'),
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
      case 'glide':
        return const Perk(gravity: 0.87);
      case 'blaze':
        return const Perk(flap: 1.16);
      case 'apex':
        return const Perk(magnet: true, hitbox: 0.88, flap: 1.08);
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
