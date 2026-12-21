import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'game/environments.dart';

/// Tuning for a single level. All distances are fractions of the screen,
/// so every phone feels the same.
/// Pipe skips. The save starts with one free skip; every
/// [kLevelsPerFreeSkip] levels cleared earns another; once the free ones are
/// gone a skip costs [kSkipEggCost] eggs, about one level's takings.
const int kSkipEggCost = 20;
const int kLevelsPerFreeSkip = 5;

/// A boss he cannot beat can be bought past, but only after he has lost it
/// once. The price climbs with the chapter so the late gates cost real eggs:
/// 50, 90, 130, 170, 210, 250, 290 for bosses 30 through 200.
const int kBossSkipBase = 50;
const int kBossSkipStep = 40;
int bossSkipCost(int index) => kBossSkipBase + kBossSkipStep * index;

class LevelConfig {
  const LevelConfig({
    required this.id,
    required this.world,
    required this.env,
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
    this.updraft = 0,
    this.downdraft = 0,
    this.thermal = 0,
    this.lightning = 0,
    this.air = 1,
    this.dark = 0,
    this.kaser = false,
  });

  final int id; // 1..30, or 0 for endless/daily
  final int world; // 1..3 difficulty tier, also the map's band
  final int env; // 0..5 the place this level is flown in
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

  /// The place's own air. Rising and sinking columns sit at fixed distances
  /// along the level, so the same stretch always pushes the same way and a
  /// player learns them instead of being shoved at random. The thermal is a
  /// pulse, the lightning a short jolt, and air scales gravity: heavy damp air
  /// drops you faster, thin air holds you up.
  final double updraft; // 0..1 rising columns
  final double downdraft; // 0..1 sinking columns
  final double thermal; // 0..1 pulsing lift
  final double lightning; // 0..1 jolts
  final double air; // 1 normal, <1 thin, >1 heavy

  /// 0 is full daylight and 1 is a pinprick around the bird. The dark is a
  /// sight hazard, never a movement one: it changes what he can see, not what
  /// the level does, so a death in it is always his own timing.
  final double dark;

  /// Kaser Hawa (كسر هوا): the sprint mode. The world keeps accelerating on
  /// its own, so speed is a moving target instead of a fixed setting.
  final bool kaser;

  static const int totalLevels = kTotalLevels;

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
    if (level > 30) return _longRun(level);
    final world = math.min(3, ((level - 1) ~/ 10) + 1);
    final step = (level - 1) % 10; // 0..9 inside the world
    final t = step / 9.0;

    switch (world) {
      case 1: // EASY - teaches the game, no tricks
        return LevelConfig(
          id: level,
          world: 1,
          env: environmentIndexFor(level),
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
          env: environmentIndexFor(level),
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
          env: environmentIndexFor(level),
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

  /// Levels 31 to 130: ten chapters of ten, each with its own place and its
  /// own force in the air. The envelope keeps climbing across the whole run,
  /// but every chapter opens a breath under the gate that ended the last one
  /// and then climbs past it, so the difficulty reads as a sawtooth inside a
  /// rising line instead of one long wall. The last level of a chapter is its
  /// gate: longer, tighter, and worth a couple of extra pipes.
  static LevelConfig _longRun(int level) {
    final chapter = chapterIndexForLevel(level);
    final step = level - kChapters[chapter].firstLevel; // 0..9
    // The first ramp climbs for chapters 6-19 and then holds: by level 131
    // speed, gap and spacing are all at their floors. The second ramp, for
    // the chapters past 200, starts from those floors and leans on the only
    // things left - a longer level, a shorter recovery between pipes, and
    // air that pushes harder than it ever did in the first two hundred.
    final second = chapter >= 22;
    final c = (chapter - 6).toDouble().clamp(0.0, 13.0); // the ramp, held at its ceiling for the last chapters
    final c2 = (chapter - 22).clamp(0, 20).toDouble(); // 1..20 in the new half
    final u = step / 9.0;
    const dip = 0.016;
    const rise = 0.027;
    final baseSpeed = 0.68 + 0.027 * c - dip + (rise + dip) * u;
    final baseGap = 0.175 - 0.003 * c + 0.008 - (0.011) * u;
    final baseSpacing = 0.85 - 0.015 * c + 0.02 - 0.035 * u;
    final speed = second ? baseSpeed + 0.004 * c2 : baseSpeed;
    final gap = second ? baseGap - 0.0015 * c2 : baseGap;
    final spacing = second ? baseSpacing - 0.006 * c2 : baseSpacing;
    final gate = step == 9;
    final pipes = second
        ? math.min(34, 28 + (0.3 * c2).round() + (gate ? 2 : 0))
        : math.min(28, 22 + ((level - 30) * 6 / 100).round() + (gate ? 2 : 0));
    final place = kChapters[chapter].place;
    // Each place pushes the air its own way, and the push grows as the
    // chapter climbs so its gate is the place at its worst.
    final grow = second ? 1.0 + 0.02 * c2 + 0.15 * u : 0.55 + 0.45 * u;
    // The dark: introduced in Pharaoh's Vault, taught at the Broken Lighthouse
    // where the beam keeps opening it up, and paid off at the Eclipse.
    final dark = switch (chapter) {
      33 => 0.55,
      34 => 0.30,
      39 => 0.60,
      42 => 0.75,
      _ => 0.0,
    };
    final forces = switch (chapter) {
      6 => (0.30, 0.0, 0.0, 0.0, 1.06), // Twilight Marsh: heavy, damp air rising
      7 => (0.0, 0.28, 0.0, 0.0, 1.0), // Lantern Town: downwash between the roofs
      8 => (0.42, 0.0, 0.30, 0.0, 1.0), // Cinder Peak: heat off the cone
      9 => (0.0, 0.32, 0.0, 0.0, 0.96), // Aurora Ice: cold air sinking
      10 => (0.34, 0.22, 0.0, 0.0, 1.0), // Jungle Falls: mist up, water dragging down
      11 => (0.0, 0.30, 0.26, 0.0, 1.0), // Red Mesa: desert thermals and sinkers
      12 => (0.0, 0.0, 0.0, 0.55, 1.0), // Storm Reach: lightning
      13 => (0.22, 0.0, 0.0, 0.0, 0.92), // Crystal Deep: thin air
      14 => (0.46, 0.0, 0.34, 0.0, 0.95), // Cloud Sea: thin air and lift
      15 => (0.30, 0.30, 0.20, 0.40, 0.94), // The Eggstar: everything at once
      16 => (0.0, 0.44, 0.0, 0.0, 1.08), // Drowned Bell: heavy water air, sinking hard
      17 => (0.52, 0.0, 0.30, 0.0, 0.94), // Salt Flats: hard lift off the white ground
      18 => (0.36, 0.0, 0.0, 0.0, 1.02), // Paper Mill: steam columns, thick air
      19 => (0.0, 0.36, 0.0, 0.62, 1.0), // Night Train: downwash and lamps that jolt
      20 => (0.0, 0.30, 0.34, 0.30, 0.90), // Glass Storm: thin air, thermals, lightning
      21 => (0.40, 0.40, 0.0, 0.30, 1.0), // The Long Night: both drafts, no light
      22 => (0.46, 0.40, 0.36, 0.46, 0.92), // Eggstar Crown: everything at its worst
      23 => (0.0, 0.30, 0.0, 0.0, 1.0), // Sirocco Gate: wind before sand
      24 => (0.40, 0.0, 0.30, 0.0, 0.92), // Mirage Shelf: lift over nothing
      25 => (0.50, 0.0, 0.0, 0.0, 1.0), // The White Desert: columns between pillars
      26 => (0.0, 0.50, 0.0, 0.0, 1.12), // Sunken Obelisk: everything heavy
      27 => (0.0, 0.26, 0.0, 0.0, 1.0), // Reed Delta: drag and a current
      28 => (0.20, 0.20, 0.0, 0.0, 1.0), // Scarab Works: the machine's own timing
      29 => (0.0, 0.0, 0.55, 0.0, 0.94), // Falcon Roost: thermals, timed
      30 => (0.30, 0.0, 0.0, 0.0, 0.92), // Salt Mirror: thin air, doubled ground
      31 => (0.0, 0.0, 0.0, 0.50, 1.0), // Bazaar of Lamps: lantern jolts
      32 => (0.26, 0.0, 0.0, 0.0, 1.0), // The Long Canal: a steady push
      33 => (0.0, 0.34, 0.0, 0.0, 1.06), // Pharaoh's Vault: the dark, sinking
      34 => (0.34, 0.34, 0.0, 0.0, 1.10), // Iron Sandstorm: dense and shoving
      35 => (0.30, 0.0, 0.24, 0.0, 1.0), // The Night Nile: a river that carries you
      36 => (0.60, 0.0, 0.30, 0.0, 0.90), // Cathedral of Wind: lift past overshoot
      37 => (0.0, 0.0, 0.0, 0.0, 1.0), // The Quiet Temple: nothing moves but you
      38 => (0.0, 0.40, 0.0, 0.0, 1.08), // Ash Garden: ash drags, air sinks
      39 => (0.0, 0.28, 0.0, 0.44, 1.0), // The Broken Lighthouse: the beam turns
      40 => (0.36, 0.0, 0.30, 0.0, 0.88), // Star Field: almost no weight
      41 => (0.42, 0.36, 0.28, 0.34, 0.98), // The Last Door: a little of everything
      _ => (0.50, 0.44, 0.34, 0.50, 0.94), // Eggstar Eclipse: everything, then the dark
    };
    return LevelConfig(
      id: level,
      world: level <= 80 ? 4 : (level <= 130 ? 5 : 6),
      env: chapter,
      speed: speed,
      gap: gap,
      pipes: pipes,
      spacing: spacing,
      eggChance: 0.72,
      moving: (0.85 + 0.15 * u).clamp(0.0, 1.0),
      wind: (0.55 + 0.45 * ((level - 31) / 99.0)).clamp(0.0, 1.0),
      label: level <= 80 ? 'EXPERT' : (level <= 130 ? 'MASTER' : 'LEGEND'),
      idea: gate ? '${place.name} gate: the place at its worst' : place.tagline,
      dark: dark,
      updraft: forces.$1 * grow,
      downdraft: forces.$2 * grow,
      thermal: forces.$3 * grow,
      lightning: forces.$4 * grow,
      air: 1 + (forces.$5 - 1) * grow,
    );
  }

  /// Endless mode: fixed medium difficulty, no finish line.
  factory LevelConfig.endless() => const LevelConfig(
        id: 0,
        world: 2,
        env: 1,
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
      env: base.env,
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

  /// Kaser Hawa: an endless sprint that never settles. Starts calm and every
  /// pipe passed pushes it faster; the same date seed gives the same daily.
  factory LevelConfig.kaser(int seed) {
    final r = math.Random(seed);
    return LevelConfig(
      id: 0,
      world: 1 + r.nextInt(3),
      env: r.nextInt(6),
      speed: 0.52,
      gap: 0.30,
      pipes: 999999,
      spacing: 1.0,
      eggChance: 0.85,
      moving: 0.35,
      wind: 0,
      kaser: true,
    );
  }

  Environment get theme => kEnvironments[env.clamp(0, kEnvironments.length - 1)];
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
    this.scale = 1.0,
  });

  final String id;
  final String name;
  final Color color;
  final String asset;
  final int price;
  final String perk;
  final String perkKey;

  /// How big this bird draws, against the base bird. The ladder climbs from a
  /// small goofy bird to a big fiery one, so a player can see the upgrade in
  /// the sky before they read the perk. The hitbox is not scaled: that is the
  /// perk's business, and a bigger picture must not cost a wider crash.
  final double scale;
}

/// The ladder: the light birds first, then the heavier ones. Every bird is
/// drawn from the player's own sprite sheets: assets/birds/anim/ holds one flap
/// cycle per bird plus the still the shop card shows.
const List<CharacterData> kCharacters = [
  CharacterData(id: 'bird_1', name: 'Origami', color: Color(0xFF9AD7F5), asset: 'assets/birds/anim/bird_1_still.webp', scale: 0.78, price: 0, perk: 'Grabs eggs from further away', perkKey: 'reach'),
  CharacterData(id: 'bird_2', name: 'Paperwing', color: Color(0xFF8FE3B0), asset: 'assets/birds/anim/bird_2_still.webp', scale: 0.84, price: 45, perk: 'Falls 10% slower', perkKey: 'slowfall'),
  CharacterData(id: 'bird_3', name: 'Nightfold', color: Color(0xFFFFD166), asset: 'assets/birds/anim/bird_3_still.webp', scale: 0.9, price: 60, perk: 'Flaps 9% harder', perkKey: 'strongflap'),
  CharacterData(id: 'bird_4', name: 'Owl', color: Color(0xFFFF9F43), asset: 'assets/birds/anim/bird_4_still.webp', scale: 0.96, price: 80, perk: 'Pulls eggs toward it', perkKey: 'magnet'),
  CharacterData(id: 'bird_5', name: 'Crag', color: Color(0xFFFF7A5C), asset: 'assets/birds/anim/bird_5_still.webp', scale: 1.02, price: 105, perk: '15% smaller hitbox', perkKey: 'small'),
  CharacterData(id: 'bird_6', name: 'Stormbeak', color: Color(0xFFE8556D), asset: 'assets/birds/anim/bird_6_still.webp', scale: 1.08, price: 135, perk: 'Pipes drift 8% slower', perkKey: 'drift'),
  CharacterData(id: 'bird_7', name: 'Cinder', color: Color(0xFFD63A2F), asset: 'assets/birds/anim/bird_7_still.webp', scale: 1.14, price: 175, perk: 'Survives the first pipe it hits', perkKey: 'shield'),
  CharacterData(id: 'bird_8', name: 'Jade', color: Color(0xFFB01818), asset: 'assets/birds/anim/bird_8_still.webp', scale: 1.22, price: 225, perk: 'Every egg is worth one more', perkKey: 'gold'),
  CharacterData(id: 'bird_9', name: 'Grumpy', color: Color(0xFF94A3B8), asset: 'assets/birds/anim/bird_9_still.webp', scale: 1.30, price: 290, perk: 'The combo holds 45% longer', perkKey: 'combo'),
  CharacterData(id: 'bird_10', name: 'Blue Bat', color: Color(0xFF38BDF8), asset: 'assets/birds/anim/bird_10_still.webp', scale: 1.38, price: 370, perk: 'Pipes carry 30% more eggs', perkKey: 'eggchance'),
  CharacterData(id: 'bird_11', name: 'Dragon', color: Color(0xFF84CC16), asset: 'assets/birds/anim/bird_11_still.webp', scale: 1.46, price: 470, perk: 'Pipes leave a 7% wider gap', perkKey: 'gap'),
  CharacterData(id: 'bird_12', name: 'Fluffy Bat', color: Color(0xFF334155), asset: 'assets/birds/anim/bird_12_still.webp', scale: 1.54, price: 600, perk: 'Never falls faster than a glide', perkKey: 'terminal'),
  CharacterData(id: 'bird_13', name: 'Icy', color: Color(0xFFE0F2FE), asset: 'assets/birds/anim/bird_13_still.webp', scale: 1.62, price: 760, perk: 'Falls softly for the first 1.6 s', perkKey: 'softstart'),
  CharacterData(id: 'bird_14', name: 'Gentleman', color: Color(0xFF7C3AED), asset: 'assets/birds/anim/bird_14_still.webp', scale: 1.70, price: 960, perk: 'Pipes come 8% less often', perkKey: 'spacing'),
  CharacterData(id: 'bird_15', name: 'Sultan', color: Color(0xFFB45309), asset: 'assets/birds/anim/bird_15_still.webp', scale: 1.28, price: 1250, perk: 'Every fifth egg is worth two more', perkKey: 'streak'),
  CharacterData(id: 'bird_17', name: 'Thornwing', color: Color(0xFF9BBF3B), asset: 'assets/birds/anim/bird_17_still.webp', scale: 1.78, price: 1450, perk: 'Steadies its fall, and a smaller hitbox', perkKey: 'thornwing'),
  CharacterData(id: 'bird_18', name: 'Static', color: Color(0xFF7DD3FC), asset: 'assets/birds/anim/bird_18_still.webp', scale: 1.86, price: 1650, perk: 'Flaps harder and holds the combo longer', perkKey: 'static'),
  CharacterData(id: 'bird_19', name: 'Carton', color: Color(0xFFC9A227), asset: 'assets/birds/anim/bird_19_still.webp', scale: 1.94, price: 1900, perk: 'Wider gaps, and pipes come less often', perkKey: 'carton'),
];

/// Nasour is not a shop bird and never joins the picker: he belongs to Daily
/// Kaser Hwa, and only that mode uses him. Kept out of [kCharacters] so no
/// list, price or perk can leak him into the rest of the game.
/// Eggs in one Daily Kaser Hwa run that count the day as done.
const int kKaserDailyTarget = 25;

const CharacterData kNasour = CharacterData(
  id: 'bird_16',
  name: 'Nasour',
  color: Color(0xFFA855F7),
  asset: 'assets/birds/anim/bird_16_still.webp',
  scale: 1.78,
  price: 0,
  perk: 'Kaser Hwa only',
  perkKey: 'none',
);

class Perk {
  const Perk({
    this.gravity = 1,
    this.flap = 1,
    this.hitbox = 1,
    this.magnet = false,
    this.eggReach = 1,
    this.pipeSpeed = 1,
    this.shield = false,
    this.eggValue = 0,
    this.gap = 1,
    this.eggChance = 1,
    this.comboHold = 1,
    this.softStart = 0,
    this.spacing = 1,
    this.terminal = 1,
    this.streak = 0,
  });

  /// How hard the bird falls, against the base bird.
  final double gravity;

  /// How hard a tap pushes it up, against the base bird.
  final double flap;

  /// The crash radius, against the base bird.
  final double hitbox;

  /// Eggs inside a quarter of the screen are dragged toward the bird.
  final bool magnet;

  /// How close the bird has to be to an egg to take it, against the base bird.
  final double eggReach;

  /// How fast the pipes travel, against the level's own speed.
  final double pipeSpeed;

  /// One crash per run is forgiven: the bird is lifted into the gap.
  final bool shield;

  /// Eggs are worth this many more than they say.
  final int eggValue;

  /// The gap between pipes, against the level's own.
  final double gap;

  /// How often a pipe carries an egg, against the level's own.
  final double eggChance;

  /// How long the combo survives between eggs, against the base 1.6 s.
  final double comboHold;

  /// Seconds at the start of a run where the fall is soft, or 0 for none.
  final double softStart;

  /// Distance between pipes, against the level's own spacing.
  final double spacing;

  /// The fastest this bird can fall, against the normal terminal speed.
  final double terminal;

  /// Extra eggs every fifth egg taken, or 0 for none.
  final int streak;

  /// Eight birds, eight different mechanisms: no two of these change the same
  /// number, so the price ladder buys a different kind of help rather than a
  /// bigger dose of the one below it.
  static Perk forKey(String key) {
    switch (key) {
      case 'reach':
        return const Perk(eggReach: 1.4);
      case 'slowfall':
        return const Perk(gravity: 0.9);
      case 'strongflap':
        return const Perk(flap: 1.09);
      case 'magnet':
        return const Perk(magnet: true);
      case 'small':
        return const Perk(hitbox: 0.85);
      case 'drift':
        return const Perk(pipeSpeed: 0.92);
      case 'shield':
        return const Perk(shield: true);
      case 'gold':
        return const Perk(eggValue: 1);
      case 'combo':
        return const Perk(comboHold: 1.45);
      case 'eggchance':
        return const Perk(eggChance: 1.3);
      case 'gap':
        return const Perk(gap: 1.07);
      case 'terminal':
        return const Perk(terminal: 0.82);
      case 'softstart':
        return const Perk(softStart: 1.6);
      case 'spacing':
        return const Perk(spacing: 1.08);
      case 'streak':
      case 'thornwing':
        return const Perk(gravity: 0.93, hitbox: 0.94);
      case 'static':
        return const Perk(flap: 1.05, comboHold: 1.2);
      case 'carton':
        return const Perk(gap: 1.05, spacing: 1.05);
        return const Perk(streak: 2);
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

CharacterData characterById(String id) {
  if (id == kNasour.id) return kNasour;
  return kCharacters.firstWhere((c) => c.id == id, orElse: () => kCharacters.first);
}

/// 1 star for finishing, 2 for half the eggs, 3 for all of them.
int starsFor({required int eggs, required int totalEggs}) {
  if (totalEggs > 0 && eggs >= totalEggs) return 3;
  if (eggs >= (totalEggs / 2).ceil()) return 2;
  return 1;
}
