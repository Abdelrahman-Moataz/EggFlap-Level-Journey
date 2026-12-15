import 'package:flutter/material.dart';

/// Which set of scenery an environment draws behind the pipes.
enum Scenery {
  blossom,
  coast,
  grove,
  peaks,
  dunes,
  reef,
  marsh,
  town,
  cinder,
  aurora,
  falls,
  mesa,
  storm,
  cave,
  clouds,
  star,
}

/// One place the player flies through. Every five levels the place changes:
/// new sky, new ground, new pipes, and its own scenery, so climbing the tour
/// reads as travel instead of a colour swap on the same meadow.
class Environment {
  const Environment({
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
    required this.scenery,
    required this.accent,
    this.accentDark = const Color(0xFF1F2937),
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
  final Scenery scenery;

  /// The colour of whatever grows or drifts here: blossom, leaves, cactus,
  /// seaweed.
  final Color accent;

  /// Shade used for the silhouette side of a prop (trunks, ridges).
  final Color accentDark;

  /// Reef is dark enough to need the vignette the night world used.
  final bool night;
}

const int kLevelsPerEnvironment = 5;

const List<Environment> kEnvironments = [
  // 1-5
  Environment(
    name: 'Spring Bloom',
    tagline: 'Blossom everywhere',
    skyTop: Color(0xFFBDEBFF),
    skyBottom: Color(0xFF86D8E8),
    hill: Color(0xFF69CC38),
    hillDark: Color(0xFF4E9E4A),
    pipe: Color(0xFF1F8048),
    pipeDark: Color(0xFF020D07),
    pipeLight: Color(0xFF20C26E),
    ground: Color(0xFF428A32),
    scenery: Scenery.blossom,
    accent: Color(0xFFF9A8D4),
    accentDark: Color(0xFF7A4A2A),
  ),
  // 6-10
  Environment(
    name: 'Summer Coast',
    tagline: 'Salt in the air',
    skyTop: Color(0xFF8FE3FF),
    skyBottom: Color(0xFF3AB6E8),
    hill: Color(0xFF2AA7D8),
    hillDark: Color(0xFF14618C),
    pipe: Color(0xFF126731),
    pipeDark: Color(0xFF010603),
    pipeLight: Color(0xFF18823E),
    ground: Color(0xFF825B0E),
    scenery: Scenery.coast,
    accent: Color(0xFF1F7A4C),
    accentDark: Color(0xFF6B4A21),
  ),
  // 11-15
  Environment(
    name: 'Autumn Grove',
    tagline: 'Leaves coming down',
    skyTop: Color(0xFFFFE0AE),
    skyBottom: Color(0xFFE8874A),
    hill: Color(0xFFD98A3C),
    hillDark: Color(0xFF8C4515),
    pipe: Color(0xFF823F06),
    pipeDark: Color(0xFF452002),
    pipeLight: Color(0xFFD5811F),
    ground: Color(0xFF7A4517),
    scenery: Scenery.grove,
    accent: Color(0xFFDC5A28),
    accentDark: Color(0xFF5B2F12),
  ),
  // 16-20
  Environment(
    name: 'Winter Peaks',
    tagline: 'Cold and quiet',
    skyTop: Color(0xFFE6F3FF),
    skyBottom: Color(0xFF9EC6F0),
    hill: Color(0xFFA0C2EE),
    hillDark: Color(0xFFB7CBE0),
    pipe: Color(0xFF1470A7),
    pipeDark: Color(0xFF042139),
    pipeLight: Color(0xFF5CC2FA),
    ground: Color(0xFF3876BB),
    scenery: Scenery.peaks,
    accent: Color(0xFF2C6E8F),
    accentDark: Color(0xFF2B4A63),
  ),
  // 21-25
  Environment(
    name: 'Desert Dunes',
    tagline: 'Nothing to stop the wind',
    skyTop: Color(0xFFFFE9B8),
    skyBottom: Color(0xFFF0A93C),
    hill: Color(0xFFE0AE5C),
    hillDark: Color(0xFFA9741F),
    pipe: Color(0xFF855809),
    pipeDark: Color(0xFF482D03),
    pipeLight: Color(0xFFE4A61B),
    ground: Color(0xFF8E6325),
    scenery: Scenery.dunes,
    accent: Color(0xFF4D7C0F),
    accentDark: Color(0xFF8A5A1E),
  ),
  // 26-30
  Environment(
    name: 'Deep Reef',
    tagline: 'Down where the light bends',
    skyTop: Color(0xFF0E6A80),
    skyBottom: Color(0xFF06364F),
    hill: Color(0xFF0C6176),
    hillDark: Color(0xFF083F55),
    pipe: Color(0xFFF9ADD5),
    pipeDark: Color(0xFFE13077),
    pipeLight: Color(0xFFFFFFFF),
    ground: Color(0xFFC9A46A),
    scenery: Scenery.reef,
    accent: Color(0xFF3FB59B),
    accentDark: Color(0xFF0B4F5E),
    night: true,
  ),
  // 31-40
  Environment(
    name: 'Twilight Marsh',
    tagline: 'Fireflies over still water',
    skyTop: Color(0xFF3B3A6B),
    skyBottom: Color(0xFF6E5E8C),
    hill: Color(0xFF456467),
    hillDark: Color(0xFF22393C),
    pipe: Color(0xFFBFB7D8),
    pipeDark: Color(0xFF8576B3),
    pipeLight: Color(0xFFFFFFFF),
    ground: Color(0xFF1C2829),
    scenery: Scenery.marsh,
    accent: Color(0xFFF2E07A),
    accentDark: Color(0xFF2C3E36),
    night: true,
  ),
  // 41-50
  Environment(
    name: 'Lantern Town',
    tagline: 'Rooftops and paper light',
    skyTop: Color(0xFF1B2447),
    skyBottom: Color(0xFF3A3568),
    hill: Color(0xFF394474),
    hillDark: Color(0xFF161C33),
    pipe: Color(0xFFE98A6B),
    pipeDark: Color(0xFF8C3B2C),
    pipeLight: Color(0xFFF7C4B0),
    ground: Color(0xFF6A78B5),
    scenery: Scenery.town,
    accent: Color(0xFFFFC46B),
    accentDark: Color(0xFF2A2136),
    night: true,
  ),
  // 51-60
  Environment(
    name: 'Cinder Peak',
    tagline: 'Ash and ember',
    skyTop: Color(0xFF2A1C24),
    skyBottom: Color(0xFF6B2F2A),
    hill: Color(0xFF5B393B),
    hillDark: Color(0xFF241618),
    pipe: Color(0xFFE16743),
    pipeDark: Color(0xFF802819),
    pipeLight: Color(0xFFF7AE93),
    ground: Color(0xFFA7756F),
    scenery: Scenery.cinder,
    accent: Color(0xFFFF7A3C),
    accentDark: Color(0xFF1C1012),
    night: true,
  ),
  // 61-70
  Environment(
    name: 'Aurora Ice',
    tagline: 'Ribbons over blue ice',
    skyTop: Color(0xFF0B2440),
    skyBottom: Color(0xFF1E5A6E),
    hill: Color(0xFFCDE9F2),
    hillDark: Color(0xFF7FA9BE),
    pipe: Color(0xFF7FE3D0),
    pipeDark: Color(0xFF2C7E82),
    pipeLight: Color(0xFFD7FFF6),
    ground: Color(0xFFE8F6FA),
    scenery: Scenery.aurora,
    accent: Color(0xFF9BFFE0),
    accentDark: Color(0xFF2B6B7A),
    night: true,
  ),
  // 71-80
  Environment(
    name: 'Jungle Falls',
    tagline: 'Mist under the canopy',
    skyTop: Color(0xFFA6E9E2),
    skyBottom: Color(0xFF2D8E9C),
    hill: Color(0xFF1E7C82),
    hillDark: Color(0xFF10505A),
    pipe: Color(0xFF0F3E40),
    pipeDark: Color(0xFF000000),
    pipeLight: Color(0xFF20CFD5),
    ground: Color(0xFF17494A),
    scenery: Scenery.falls,
    accent: Color(0xFFE9F7B8),
    accentDark: Color(0xFF16382A),
  ),
  // 81-90
  Environment(
    name: 'Red Mesa',
    tagline: 'Thermals off the canyon floor',
    skyTop: Color(0xFFFFC08A),
    skyBottom: Color(0xFFE87A4E),
    hill: Color(0xFFB8563A),
    hillDark: Color(0xFF7A3122),
    pipe: Color(0xFF7A371A),
    pipeDark: Color(0xFF3C1A0F),
    pipeLight: Color(0xFFF07C39),
    ground: Color(0xFF87402B),
    scenery: Scenery.mesa,
    accent: Color(0xFFFFD9A0),
    accentDark: Color(0xFF5E2A1B),
  ),
  // 91-100
  Environment(
    name: 'Storm Reach',
    tagline: 'Rain, thunder and crosswind',
    skyTop: Color(0xFF1D2A36),
    skyBottom: Color(0xFF35454F),
    hill: Color(0xFF445A64),
    hillDark: Color(0xFF1E2B33),
    pipe: Color(0xFFC9D6DE),
    pipeDark: Color(0xFF5F7079),
    pipeLight: Color(0xFFF2F8FC),
    ground: Color(0xFF8B99A1),
    scenery: Scenery.storm,
    accent: Color(0xFFEAF4FF),
    accentDark: Color(0xFF232C35),
  ),
  // 101-110
  Environment(
    name: 'Crystal Deep',
    tagline: 'Glow in the stone',
    skyTop: Color(0xFF161033),
    skyBottom: Color(0xFF2E2059),
    hill: Color(0xFF412F73),
    hillDark: Color(0xFF1E1540),
    pipe: Color(0xFF9C7BF0),
    pipeDark: Color(0xFF4F339E),
    pipeLight: Color(0xFFD8C9FF),
    ground: Color(0xFF7159C1),
    scenery: Scenery.cave,
    accent: Color(0xFF7CE8FF),
    accentDark: Color(0xFF120C26),
    night: true,
  ),
  // 111-120
  Environment(
    name: 'Cloud Sea',
    tagline: 'Islands above the weather',
    skyTop: Color(0xFF8FD4FF),
    skyBottom: Color(0xFFF2C6E4),
    hill: Color(0xFFFFFFFF),
    hillDark: Color(0xFFB9CFE6),
    pipe: Color(0xFF1466BB),
    pipeDark: Color(0xFF1A324B),
    pipeLight: Color(0xFF59AEFF),
    ground: Color(0xFF2F6FB8),
    scenery: Scenery.clouds,
    accent: Color(0xFFFFFFFF),
    accentDark: Color(0xFF9FB6CC),
  ),
  // 121-130
  Environment(
    name: 'The Eggstar',
    tagline: 'The end of the journey',
    skyTop: Color(0xFF070A1F),
    skyBottom: Color(0xFF1B1140),
    hill: Color(0xFF372878),
    hillDark: Color(0xFF120C2C),
    pipe: Color(0xFFFFC94D),
    pipeDark: Color(0xFF9A6B10),
    pipeLight: Color(0xFFFFE9A8),
    ground: Color(0xFF5B46C8),
    scenery: Scenery.star,
    accent: Color(0xFFFFE9A8),
    accentDark: Color(0xFF0B0820),
    night: true,
  ),
  // 131-140
  Environment(
    name: 'Drowned Bell',
    tagline: 'A bell under the water',
    skyTop: Color(0xFF0F2B3D),
    skyBottom: Color(0xFF123F52),
    hill: Color(0xFF14505F),
    hillDark: Color(0xFF06222C),
    pipe: Color(0xFF0E4A4A),
    pipeDark: Color(0xFF02100F),
    pipeLight: Color(0xFF177E76),
    ground: Color(0xFF0A2F35),
    scenery: Scenery.reef,
    accent: Color(0xFF7DD3C0),
    accentDark: Color(0xFF05252B),
    night: true,
  ),
  // 141-150
  Environment(
    name: 'Salt Flats',
    tagline: 'White ground, hard light',
    skyTop: Color(0xFFF4F7FB),
    skyBottom: Color(0xFFCFE3F0),
    hill: Color(0xFFE7EEF4),
    hillDark: Color(0xFFB9CBD8),
    pipe: Color(0xFF6C7C8C),
    pipeDark: Color(0xFF2B3642),
    pipeLight: Color(0xFF9FB2C0),
    ground: Color(0xFFDFE8EF),
    scenery: Scenery.dunes,
    accent: Color(0xFF9CC6D8),
    accentDark: Color(0xFF7E93A3),
  ),
  // 151-160
  Environment(
    name: 'Paper Mill',
    tagline: 'Steam and cut paper',
    skyTop: Color(0xFFFFF3DC),
    skyBottom: Color(0xFFF0D3A8),
    hill: Color(0xFFD9B98A),
    hillDark: Color(0xFF8C6A42),
    pipe: Color(0xFF7A5A34),
    pipeDark: Color(0xFF2A1B0D),
    pipeLight: Color(0xFFB08A55),
    ground: Color(0xFFB99A6B),
    scenery: Scenery.grove,
    accent: Color(0xFFE8D7B5),
    accentDark: Color(0xFF6B4E2E),
  ),
  // 161-170
  Environment(
    name: 'Night Train',
    tagline: 'Lamps going past',
    skyTop: Color(0xFF10162B),
    skyBottom: Color(0xFF1E2A4A),
    hill: Color(0xFF243354),
    hillDark: Color(0xFF0B1224),
    pipe: Color(0xFF2B3A5C),
    pipeDark: Color(0xFF060A16),
    pipeLight: Color(0xFF5C74A6),
    ground: Color(0xFF16203A),
    scenery: Scenery.town,
    accent: Color(0xFFFFD166),
    accentDark: Color(0xFF0A1020),
    night: true,
  ),
  // 171-180
  Environment(
    name: 'Glass Storm',
    tagline: 'Everything sharp',
    skyTop: Color(0xFFB9E8F2),
    skyBottom: Color(0xFF6FB7CE),
    hill: Color(0xFF8FD3E0),
    hillDark: Color(0xFF3F7E92),
    pipe: Color(0xFF2F6E86),
    pipeDark: Color(0xFF0B2733),
    pipeLight: Color(0xFF7FD2E6),
    ground: Color(0xFF4F93A6),
    scenery: Scenery.storm,
    accent: Color(0xFFE3FBFF),
    accentDark: Color(0xFF2C6070),
  ),
  // 181-190
  Environment(
    name: 'The Long Night',
    tagline: 'No sky at all',
    skyTop: Color(0xFF070A14),
    skyBottom: Color(0xFF111827),
    hill: Color(0xFF161F33),
    hillDark: Color(0xFF05070E),
    pipe: Color(0xFF1B2337),
    pipeDark: Color(0xFF02040A),
    pipeLight: Color(0xFF3E4C6B),
    ground: Color(0xFF0B1020),
    scenery: Scenery.cave,
    accent: Color(0xFF8B9BD6),
    accentDark: Color(0xFF05070E),
    night: true,
  ),
  // 191-200
  Environment(
    name: 'Eggstar Crown',
    tagline: 'The top of the tour',
    skyTop: Color(0xFF2A1240),
    skyBottom: Color(0xFF7B2D6B),
    hill: Color(0xFF9A3E77),
    hillDark: Color(0xFF40143A),
    pipe: Color(0xFF6B2A5C),
    pipeDark: Color(0xFF1A0618),
    pipeLight: Color(0xFFC66AA5),
    ground: Color(0xFF4A1B45),
    scenery: Scenery.star,
    accent: Color(0xFFFFD166),
    accentDark: Color(0xFF2A0E28),
    night: true,
  ),

];

/// One chapter of the tour: one place, a run of levels, and the chapter gate
/// at the end of it. The first six chapters are the five-level opening tour;
/// the ten after them are the long ones, ten levels each.
class Chapter {
  const Chapter({required this.firstLevel, required this.levels, required this.env});

  final int firstLevel;
  final int levels;
  final int env;

  int get lastLevel => firstLevel + levels - 1;
  int get number => kChapters.indexOf(this) + 1;
  Environment get place => kEnvironments[env];
}

/// The whole tour, in order. Level numbers are the player's save, so the
/// opening six chapters keep the exact levels they always had.
const List<Chapter> kChapters = [
  Chapter(firstLevel: 1, levels: 5, env: 0), // Spring Bloom
  Chapter(firstLevel: 6, levels: 5, env: 1), // Summer Coast
  Chapter(firstLevel: 11, levels: 5, env: 2), // Autumn Grove
  Chapter(firstLevel: 16, levels: 5, env: 3), // Winter Peaks
  Chapter(firstLevel: 21, levels: 5, env: 4), // Desert Dunes
  Chapter(firstLevel: 26, levels: 5, env: 5), // Deep Reef
  Chapter(firstLevel: 31, levels: 10, env: 6), // Twilight Marsh
  Chapter(firstLevel: 41, levels: 10, env: 7), // Lantern Town
  Chapter(firstLevel: 51, levels: 10, env: 8), // Cinder Peak
  Chapter(firstLevel: 61, levels: 10, env: 9), // Aurora Ice
  Chapter(firstLevel: 71, levels: 10, env: 10), // Jungle Falls
  Chapter(firstLevel: 81, levels: 10, env: 11), // Red Mesa
  Chapter(firstLevel: 91, levels: 10, env: 12), // Storm Reach
  Chapter(firstLevel: 101, levels: 10, env: 13), // Crystal Deep
  Chapter(firstLevel: 111, levels: 10, env: 14), // Cloud Sea
  Chapter(firstLevel: 121, levels: 10, env: 15), // The Eggstar
  Chapter(firstLevel: 131, levels: 10, env: 16), // Drowned Bell
  Chapter(firstLevel: 141, levels: 10, env: 17), // Salt Flats
  Chapter(firstLevel: 151, levels: 10, env: 18), // Paper Mill
  Chapter(firstLevel: 161, levels: 10, env: 19), // Night Train
  Chapter(firstLevel: 171, levels: 10, env: 20), // Glass Storm
  Chapter(firstLevel: 181, levels: 10, env: 21), // The Long Night
  Chapter(firstLevel: 191, levels: 10, env: 22), // Eggstar Crown
];

const int kTotalLevels = 200;

int chapterIndexForLevel(int level) {
  final l = level.clamp(1, kTotalLevels);
  for (var i = kChapters.length - 1; i >= 0; i--) {
    if (l >= kChapters[i].firstLevel) return i;
  }
  return 0;
}

Chapter chapterForLevel(int level) => kChapters[chapterIndexForLevel(level)];

/// Which place a level is flown in. One place per chapter.
int environmentIndexFor(int level) => chapterForLevel(level).env;

Environment environmentFor(int level) => kEnvironments[environmentIndexFor(level)];
