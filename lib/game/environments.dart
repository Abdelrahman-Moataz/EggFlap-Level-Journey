import 'package:flutter/material.dart';

/// Which set of scenery an environment draws behind the pipes.
enum Scenery { blossom, coast, grove, peaks, dunes, reef }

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
    hill: Color(0xFF8FD96B),
    hillDark: Color(0xFF4E9E4A),
    pipe: Color(0xFF2FC46E),
    pipeDark: Color(0xFF12703F),
    pipeLight: Color(0xFF6EE7A8),
    ground: Color(0xFF5FBE4A),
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
    pipe: Color(0xFF22C55E),
    pipeDark: Color(0xFF15803D),
    pipeLight: Color(0xFF4ADE80),
    ground: Color(0xFFF2CE86),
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
    pipe: Color(0xFFA24E08),
    pipeDark: Color(0xFF5A2A03),
    pipeLight: Color(0xFFE08C2A),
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
    hill: Color(0xFFF4F8FD),
    hillDark: Color(0xFFB7CBE0),
    pipe: Color(0xFF3EA8E8),
    pipeDark: Color(0xFF0B5390),
    pipeLight: Color(0xFFB7E4FD),
    ground: Color(0xFFE4EDF7),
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
    pipe: Color(0xFFA9700C),
    pipeDark: Color(0xFF6B4305),
    pipeLight: Color(0xFFE8B33C),
    ground: Color(0xFFD3A055),
    scenery: Scenery.dunes,
    accent: Color(0xFF4D7C0F),
    accentDark: Color(0xFF8A5A1E),
  ),
  // 26-30
  Environment(
    name: 'Deep Reef',
    tagline: 'Down where the light bends',
    skyTop: Color(0xFF12869C),
    skyBottom: Color(0xFF06364F),
    hill: Color(0xFF0E6E86),
    hillDark: Color(0xFF083F55),
    pipe: Color(0xFFF472B6),
    pipeDark: Color(0xFF9D174D),
    pipeLight: Color(0xFFFBCFE8),
    ground: Color(0xFFC9A46A),
    scenery: Scenery.reef,
    accent: Color(0xFF3FB59B),
    accentDark: Color(0xFF0B4F5E),
    night: true,
  ),
];

/// Levels 1-5 are the first environment, 6-10 the second, and so on.
int environmentIndexFor(int level) =>
    ((level.clamp(1, 30) - 1) ~/ kLevelsPerEnvironment).clamp(0, kEnvironments.length - 1);

Environment environmentFor(int level) => kEnvironments[environmentIndexFor(level)];
