import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../game/environments.dart';
import '../models.dart';
import '../save_game.dart';
import '../widgets/chapter_rail.dart';
import '../widgets/ui.dart';
import 'game_screen.dart';

/// World Tour: one continuous path, thirty levels, level 1 at the bottom and
/// level 30 at the top, so the only way to go is up. Each node carries a small
/// scene disc from its environment, and the map's backdrop changes place as
/// the path climbs: spring, summer coast, autumn, snow, dunes, and finally the
/// reef.
const int _totalLevels = kTotalLevels;
const double _stepY = 92;
const double _topPad = 64;
const double _bottomPad = 118;
const double _nodeBox = 58;

double _contentHeight() => _topPad + _bottomPad + _stepY * (_totalLevels - 1) + 40;

/// Node centres in content coordinates: y counted from the top of the scroll,
/// so level 30 sits highest and level 1 lowest.
List<Offset> _layout(double width) {
  final out = <Offset>[];
  for (var i = 0; i < _totalLevels; i++) {
    final y = _topPad + (_totalLevels - 1 - i) * _stepY + _nodeBox / 2;
    final x = width * 0.5 + math.sin(i * 1.05 + 0.55) * (width * 0.34);
    out.add(Offset(x.clamp(_nodeBox / 2 + 4, width - _nodeBox / 2 - 4), y));
  }
  return out;
}

/// One smooth road through the nodes, Catmull-Rom so it passes through every
/// node and never bulges past the ones either side of it.
Path _roadPath(List<Offset> nodes, int from, int to) {
  final path = Path()..moveTo(nodes[from].dx, nodes[from].dy);
  if (to <= from) return path;
  for (var i = from; i < to; i++) {
    final p0 = nodes[i > from ? i - 1 : i];
    final p1 = nodes[i];
    final p2 = nodes[i + 1];
    final p3 = nodes[i + 2 <= to ? i + 2 : to];
    final c1 = Offset(p1.dx + (p2.dx - p0.dx) / 6, p1.dy + (p2.dy - p0.dy) / 6);
    final c2 = Offset(p2.dx - (p3.dx - p1.dx) / 6, p2.dy - (p3.dy - p1.dy) / 6);
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path;
}

class LevelMapScreen extends StatefulWidget {
  const LevelMapScreen({super.key, required this.state});

  final AppState state;

  @override
  State<LevelMapScreen> createState() => _LevelMapScreenState();
}

class _LevelMapScreenState extends State<LevelMapScreen> with TickerProviderStateMixin {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<int> _worldAt = ValueNotifier<int>(0);
  double _viewport = 600;
  bool _opened = false;

  /// The bird that walks the tour: it stands on the level you are up to and
  /// walks the road to the next one when you tap it.
  late final AnimationController _idle;
  late final AnimationController _walk;
  int _birdLevel = 1;
  int? _walkTarget;
  List<Offset> _nodes = const [];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncWorld);
    _birdLevel = widget.state.save.highestLevel.clamp(1, _totalLevels);
    _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
    _walk = AnimationController(vsync: this, duration: const Duration(milliseconds: 850));
  }

  @override
  void dispose() {
    _scroll.removeListener(_syncWorld);
    _scroll.dispose();
    _worldAt.dispose();
    _idle.dispose();
    _walk.dispose();
    super.dispose();
  }

  void _openLevel(int id) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => GameScreen(state: widget.state, level: LevelConfig.forLevel(id), levelId: id),
    ));
  }

  /// Walk the bird along the road to [level], then open that level.
  void _walkToAndOpen(int level) {
    final target = level.clamp(1, _totalLevels);
    if (_walk.isAnimating) return;
    if (target == _birdLevel) {
      _openLevel(target);
      return;
    }
    setState(() => _walkTarget = target);
    _walk.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        _birdLevel = target;
        _walkTarget = null;
      });
      _openLevel(target);
    });
  }

  /// Jump the tour to the first level of a chapter from the rail.
  void _jumpToChapter(int c) {
    final nodes = _nodes;
    if (!_scroll.hasClients) return;
    final lvl = kChapters[c].firstLevel.clamp(1, _totalLevels);
    final target = (nodes[lvl - 1].dy - _viewport * 0.55)
        .clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.animateTo(target,
        duration: const Duration(milliseconds: 420), curve: Curves.easeInOut);
  }

  /// Which world the middle of the screen is showing, for the header chip.
  void _syncWorld() {
    if (!_scroll.hasClients) return;
    final y = _scroll.offset + _viewport * 0.45;
    final index = ((_topPad + (_totalLevels - 1) * _stepY - y) / _stepY).round();
    final level = (index + 1).clamp(1, _totalLevels);
    final w = environmentIndexFor(level);
    if (w != _worldAt.value) _worldAt.value = w;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF100B2E),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.state,
          builder: (context, _) {
            final save = widget.state.save;
            return Column(
              children: [
                _header(context, save),
                Expanded(
                  child: Stack(children: [
                  Positioned.fill(child: LayoutBuilder(
                    builder: (context, c) {
                      _viewport = c.maxHeight;
                      final nodes = _layout(c.maxWidth);
                      _nodes = nodes;
                      if (!_opened) {
                        _opened = true;
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!_scroll.hasClients) return;
                          final here = nodes[save.highestLevel.clamp(1, _totalLevels) - 1];
                          final target = (here.dy - c.maxHeight * 0.55)
                              .clamp(0.0, _scroll.position.maxScrollExtent);
                          _scroll.jumpTo(target);
                          _syncWorld();
                        });
                      }
                      final height = math.max(_contentHeight(), c.maxHeight);
                      return SingleChildScrollView(
                        controller: _scroll,
                        child: SizedBox(
                          width: c.maxWidth,
                          height: height,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(child: CustomPaint(painter: _MapBackground(nodes: nodes))),
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _RoadPainter(nodes: nodes, highestLevel: save.highestLevel),
                                ),
                              ),
                              for (var i = 0; i < _totalLevels; i++)
                                Positioned(
                                  left: nodes[i].dx - _nodeBox / 2,
                                  top: nodes[i].dy - _nodeBox / 2,
                                  child: _node(context, i + 1, save),
                                ),
                              Positioned.fill(child: _birdOnMap(nodes, save)),
                            ],
                          ),
                        ),
                      );
                    },
                  )),
                  Positioned(
                    right: 4,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: ValueListenableBuilder<int>(
                        valueListenable: _worldAt,
                        builder: (context, w, _) => ChapterRail(
                          current: w,
                          unlocked: chapterIndexForLevel(save.highestLevel),
                          light: !kEnvironments[w].night,
                          onPick: _jumpToChapter,
                        ),
                      ),
                    ),
                  ),
                  ]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(BuildContext context, SaveGame save) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 2),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: _worldAt,
              builder: (context, w, _) {
                final world = kEnvironments[w];
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('World Tour',
                        style: TextStyle(fontFamily: 'Fredoka', fontSize: 20, color: Colors.white)),
                    const SizedBox(height: 1),
                    Text(
                      'CHAPTER ${w + 1}  ·  ${world.name.toUpperCase()}  ·  ${kChapters[w].firstLevel}-${kChapters[w].lastLevel}',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          EggPill(count: save.eggs),
        ],
      ),
    );
  }

  /// The tour bird, drawn on top of the road. It stands on the level you are
  /// up to, and when you tap it (or tap a level further along) it walks the
  /// road to that level, hops at the door, and the level opens.
  Widget _birdOnMap(List<Offset> nodes, SaveGame save) {
    final character = characterById(save.selected);
    return AnimatedBuilder(
      animation: Listenable.merge([_idle, _walk]),
      builder: (context, _) {
        final from = (_birdLevel - 1).clamp(0, nodes.length - 1);
        final to = ((_walkTarget ?? _birdLevel) - 1).clamp(0, nodes.length - 1);
        var pos = nodes[from];
        var walking = false;
        var hop = 0.0;
        if (to != from) {
          walking = true;
          final path = _roadPath(nodes, from, to);
          final metric = path.computeMetrics().first;
          final t = Curves.easeInOut.transform(_walk.value);
          final at = metric.getTangentForOffset(metric.length * t);
          if (at != null) pos = at.position;
          hop = math.sin(math.pi * _walk.value) * 8;
        }
        final facing = to < from ? -1 : 1;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: pos.dx + 6,
              top: pos.dy - 66 - hop,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Sfx.instance.play('click');
                  _walkToAndOpen((_birdLevel + 1).clamp(1, _totalLevels));
                },
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: CustomPaint(
                    painter: _MapBirdPainter(
                      color: character.color,
                      beat: _idle.value,
                      walking: walking,
                      facing: facing,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _node(BuildContext context, int id, SaveGame save) {
    final unlocked = id <= save.highestLevel;
    final stars = save.stars[id] ?? 0;
    final isCurrent = id == save.highestLevel;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Sfx.instance.play('click');
        if (!unlocked) return;
        _walkToAndOpen(id);
      },
      child: SizedBox(
        width: _nodeBox,
        height: _nodeBox + 16,
        child: Column(
          children: [
            SizedBox(
              width: _nodeBox,
              height: _nodeBox,
              child: CustomPaint(painter: _NodeArt(level: id, unlocked: unlocked, current: isCurrent)),
            ),
            const SizedBox(height: 2),
            if (unlocked) StarRow(stars: stars, size: 7) else const SizedBox(height: 9),
          ],
        ),
      ),
    );
  }
}

/// The road: one smooth line through all thirty nodes, the climbed part warm,
/// the road ahead pale, with a soft dark edge so it reads on a bright sky.
class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.nodes, required this.highestLevel});

  final List<Offset> nodes;
  final int highestLevel;


  @override
  void paint(Canvas canvas, Size size) {
    final base = _roadPath(nodes, 0, nodes.length - 1);
    canvas.drawPath(
      base,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18
        ..strokeCap = StrokeCap.round
        ..color = Colors.black.withValues(alpha: 0.12),
    );
    canvas.drawPath(
      base,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.55),
    );
    if (highestLevel > 1) {
      final walked = _roadPath(nodes, 0, (highestLevel - 1).clamp(0, nodes.length - 1));
      canvas.drawPath(
        walked,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 13
          ..strokeCap = StrokeCap.round
          ..color = kYellow,
      );
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.highestLevel != highestLevel || old.nodes != nodes;
}

/// The map backdrop: one band per environment, spring at the bottom and the
/// reef at the top, with a soft join between neighbours and a small motif
/// from each place so the climb reads as travel.
class _MapBackground extends CustomPainter {
  _MapBackground({required this.nodes});

  final List<Offset> nodes;

  /// The y of the seam between chapter [c] and the chapter above it.
  double _seamAbove(int c, double h) {
    final last = kChapters[c].lastLevel - 1; // this chapter's highest node
    if (c == kChapters.length - 1) return 0;
    return (nodes[last].dy + nodes[last + 1].dy) / 2;
  }

  double _seamBelow(int c, double h) {
    if (c == 0) return h;
    final first = kChapters[c].firstLevel - 1;
    return (nodes[first - 1].dy + nodes[first].dy) / 2;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final tops = <double>[];
    final bottoms = <double>[];
    for (var c = 0; c < kEnvironments.length; c++) {
      tops.add(_seamAbove(c, h));
      bottoms.add(_seamBelow(c, h));
    }
    for (var c = 0; c < kEnvironments.length; c++) {
      final env = kEnvironments[c];
      final rect = Rect.fromLTRB(0, tops[c], size.width, bottoms[c]);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [env.skyTop, env.skyBottom],
          ).createShader(rect),
      );
      _motif(canvas, size, env, c, tops[c], bottoms[c]);
    }
    // Soften each seam so a place does not end on a hard line.
    for (var c = 0; c < kEnvironments.length - 1; c++) {
      final y = tops[c];
      final rect = Rect.fromLTRB(0, y - 45, size.width, y + 45);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [kEnvironments[c + 1].skyBottom, kEnvironments[c].skyTop],
          ).createShader(rect),
      );
    }
  }

  void _motif(Canvas canvas, Size size, Environment env, int c, double top, double bottom) {
    final span = bottom - top;
    final w = size.width;
    final horizon = bottom - span * 0.32;

    // Ground under a real horizon line, so each chapter reads as a place with
    // a sky above it instead of a flat colour band.
    canvas.drawRect(Rect.fromLTRB(0, horizon, w, bottom), Paint()..color = env.hill);
    canvas.drawRect(
      Rect.fromLTRB(0, horizon, w, horizon + math.max(2.0, span * 0.014)),
      Paint()..color = env.hillDark.withValues(alpha: 0.55),
    );

    switch (env.scenery) {
      case Scenery.blossom:
        for (var i = 0; i < 5; i++) {
          final x = w * (0.08 + i * 0.21);
          _tree(canvas, x, horizon + span * 0.10, env, 1.0);
        }
      case Scenery.coast:
        // Water above the sand, with glints, and palms on the sand.
        canvas.drawRect(
          Rect.fromLTRB(0, horizon, w, horizon + span * 0.16),
          Paint()..color = env.hill.withValues(alpha: 0.85),
        );
        for (var i = 0; i < 9; i++) {
          final x = w * (0.03 + (i * 0.113) % 0.94);
          canvas.drawRect(
            Rect.fromLTWH(x, horizon + span * 0.03 + (i % 3) * span * 0.035, w * 0.05, 1.8),
            Paint()..color = Colors.white.withValues(alpha: 0.35),
          );
        }
        for (var i = 0; i < 3; i++) {
          _palm(canvas, w * (0.16 + i * 0.32), bottom - span * 0.06, env, 1.0);
        }
      case Scenery.grove:
        for (var i = 0; i < 5; i++) {
          _tree(canvas, w * (0.06 + i * 0.22), horizon + span * 0.12, env, 1.05);
        }
      case Scenery.peaks:
        for (var i = 0; i < 3; i++) {
          final cx = w * (0.18 + i * 0.32);
          final peak = horizon - span * 0.30;
          final half = w * 0.20;
          canvas.drawPath(
            Path()
              ..moveTo(cx - half, horizon)
              ..lineTo(cx, peak)
              ..lineTo(cx + half, horizon)
              ..close(),
            Paint()..color = env.hillDark.withValues(alpha: 0.60),
          );
          canvas.drawPath(
            Path()
              ..moveTo(cx - half * 0.30, peak + span * 0.08)
              ..lineTo(cx, peak)
              ..lineTo(cx + half * 0.30, peak + span * 0.08)
              ..close(),
            Paint()..color = Colors.white.withValues(alpha: 0.80),
          );
        }
        for (var i = 0; i < 4; i++) {
          _pine(canvas, w * (0.10 + i * 0.24), horizon + span * 0.13, env, 1.0);
        }
      case Scenery.dunes:
        for (var i = 0; i < 3; i++) {
          final x = w * (0.20 + i * 0.28);
          _cactus(canvas, x, horizon + span * 0.14, env, 1.0);
        }
        canvas.drawOval(
          Rect.fromCenter(center: Offset(w * 0.62, horizon + span * 0.06), width: w * 0.24, height: span * 0.10),
          Paint()..color = env.hillDark.withValues(alpha: 0.35),
        );
      case Scenery.reef:
        for (final g in [
          [w * 0.26, top + span * 0.30, 90.0],
          [w * 0.76, top + span * 0.62, 70.0],
        ]) {
          final rect = Rect.fromCircle(center: Offset(g[0], g[1]), radius: g[2]);
          canvas.drawCircle(
            Offset(g[0], g[1]),
            g[2],
            Paint()
              ..shader = RadialGradient(
                colors: [
                  const Color(0xFF67E8F9).withValues(alpha: 0.28),
                  const Color(0xFF67E8F9).withValues(alpha: 0.0),
                ],
              ).createShader(rect),
          );
        }
        for (var i = 0; i < 18; i++) {
          final x = w * ((i * 0.191) % 1.0);
          final y = top + span * ((i * 0.271) % 0.9);
          canvas.drawCircle(
            Offset(x, y),
            1.2 + (i % 3) * 1.2,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = Colors.white.withValues(alpha: 0.38),
          );
        }
        for (var i = 0; i < 3; i++) {
          _coral(canvas, w * (0.18 + i * 0.30), horizon + span * 0.10, env, 1.0);
        }
      default:
        break;
    }
  }

  void _tree(Canvas canvas, double x, double baseY, Environment env, double s) {
    canvas.drawRect(
      Rect.fromLTWH(x - 3 * s, baseY - 26 * s, 6 * s, 26 * s),
      Paint()..color = env.accentDark.withValues(alpha: 0.55),
    );
    canvas.drawCircle(Offset(x, baseY - 34 * s), 16 * s, Paint()..color = env.accent.withValues(alpha: 0.75));
    canvas.drawCircle(Offset(x - 12 * s, baseY - 26 * s), 11 * s, Paint()..color = env.accent.withValues(alpha: 0.65));
    canvas.drawCircle(Offset(x + 12 * s, baseY - 27 * s), 10 * s, Paint()..color = env.accent.withValues(alpha: 0.65));
  }

  void _palm(Canvas canvas, double x, double baseY, Environment env, double s) {
    final trunk = Path()
      ..moveTo(x, baseY)
      ..quadraticBezierTo(x + 8 * s, baseY - 20 * s, x + 4 * s, baseY - 38 * s);
    canvas.drawPath(
      trunk,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * s
        ..strokeCap = StrokeCap.round
        ..color = env.accentDark.withValues(alpha: 0.75),
    );
    final top = Offset(x + 4 * s, baseY - 38 * s);
    for (var f = 0; f < 4; f++) {
      final a = -math.pi / 2 + (f - 1.5) * 0.62;
      canvas.drawOval(
        Rect.fromCenter(
          center: top + Offset(math.cos(a) * 15 * s, math.sin(a) * 15 * s),
          width: 30 * s,
          height: 9 * s,
        ),
        Paint()..color = env.accent.withValues(alpha: 0.8),
      );
    }
  }

  void _pine(Canvas canvas, double x, double baseY, Environment env, double s) {
    final paint = Paint()..color = env.accent.withValues(alpha: 0.85);
    for (var t = 0; t < 3; t++) {
      final ty = baseY - 14 * s * t;
      final tw = 15 * s * (1 - t * 0.22);
      canvas.drawPath(
        Path()
          ..moveTo(x - tw, ty)
          ..lineTo(x, ty - 26 * s)
          ..lineTo(x + tw, ty)
          ..close(),
        paint,
      );
    }
  }

  void _cactus(Canvas canvas, double x, double baseY, Environment env, double s) {
    final paint = Paint()..color = env.accent.withValues(alpha: 0.85);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x - 5 * s, baseY - 34 * s, 10 * s, 34 * s), Radius.circular(5 * s)),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x - 18 * s, baseY - 26 * s, 10 * s, 14 * s), Radius.circular(5 * s)),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x + 8 * s, baseY - 21 * s, 10 * s, 12 * s), Radius.circular(5 * s)),
      paint,
    );
  }

  void _coral(Canvas canvas, double x, double baseY, Environment env, double s) {
    final stem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * s
      ..strokeCap = StrokeCap.round
      ..color = env.accent.withValues(alpha: 0.85);
    for (var a = 0; a < 3; a++) {
      final lean = (a - 1) * 0.5;
      canvas.drawPath(
        Path()
          ..moveTo(x, baseY)
          ..quadraticBezierTo(x + lean * 8 * s, baseY - 16 * s, x + lean * 14 * s, baseY - 28 * s),
        stem,
      );
    }
    for (var a = 0; a < 3; a++) {
      canvas.drawCircle(
        Offset(x + (a - 1) * 14 * s, baseY - 28 * s),
        4 * s,
        Paint()..color = const Color(0xFFF9A8D4).withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_MapBackground old) => old.nodes != nodes;
}

/// A level node: a scene disc in its world's colours, a small glyph for what
/// the level is, the level number on a badge, dimmed and padlocked when the
/// level has not been reached yet.
class _NodeArt extends CustomPainter {
  _NodeArt({required this.level, required this.unlocked, required this.current});

  final int level;
  final bool unlocked;
  final bool current;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    final env = environmentIndexFor(level);
    final world = env % 3;
    final theme = kEnvironments[env];

    canvas.drawCircle(c + const Offset(0, 3), r, Paint()..color = Colors.black.withValues(alpha: 0.20));

    var light = Color.lerp(theme.pipeLight, Colors.white, 0.30)!;
    var dark = theme.pipeDark;
    if (!unlocked) {
      light = Color.lerp(light, const Color(0xFF8FA6BB), 0.70)!;
      dark = Color.lerp(dark, const Color(0xFF5C748A), 0.70)!;
    }
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, dark],
        ).createShader(rect),
    );
    canvas.drawCircle(c, r * 0.74, Paint()..color = Colors.white.withValues(alpha: unlocked ? 0.13 : 0.07));

    _glyph(canvas, c, r, world, unlocked ? 0.94 : 0.62);

    if (current) {
      canvas.drawCircle(
        c,
        r + 5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = kYellow.withValues(alpha: 0.55),
      );
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = current ? 3.4 : 2.4
        ..color = current ? kYellow : Colors.white.withValues(alpha: unlocked ? 0.95 : 0.60),
    );

    // The badge: level number when he can play it, a padlock when he cannot.
    final badge = c + Offset(r * 0.66, r * 0.66);
    const badgeR = 10.0;
    canvas.drawCircle(badge, badgeR, Paint()..color = Colors.black.withValues(alpha: 0.18));
    canvas.drawCircle(
      badge,
      badgeR,
      Paint()..color = unlocked ? Colors.white : const Color(0xFF1E293B),
    );
    canvas.drawCircle(
      badge,
      badgeR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = current ? kYellow : Colors.white.withValues(alpha: 0.85),
    );
    if (unlocked) {
      final tp = TextPainter(
        text: TextSpan(
          text: '$level',
          style: TextStyle(
            fontFamily: 'Fredoka',
            fontSize: level >= 10 ? 9.5 : 10.5,
            height: 1.0,
            color: const Color(0xFF0C4A6E),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, badge - Offset(tp.width / 2, tp.height / 2));
    } else {
      final lock = Paint()..color = Colors.white.withValues(alpha: 0.92);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: badge + const Offset(0, 1.5), width: 8, height: 6),
          const Radius.circular(1.4),
        ),
        lock,
      );
      canvas.drawArc(
        Rect.fromCenter(center: badge + const Offset(0, -2.4), width: 6.4, height: 7),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.92),
      );
    }
  }

  /// One small glyph per node, chosen from its world's set and varied by level
  /// so a meadow node never reads the same as a canyon node.
  void _glyph(Canvas canvas, Offset c, double r, int world, double alpha) {
    final fill = Paint()..color = Colors.white.withValues(alpha: alpha);
    final stroke = Paint()
      ..color = Colors.white.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final kind = (level - 1) % 3;
    final s = r * 0.62;

    if (world == 0) {
      if (kind == 0) {
        // A hill with the sun coming up behind it.
        canvas.drawCircle(c + Offset(s * 0.45, -s * 0.55), s * 0.26, fill);
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - s, c.dy + s * 0.5)
            ..quadraticBezierTo(c.dx - s * 0.2, c.dy - s * 0.9, c.dx + s, c.dy + s * 0.5)
            ..close(),
          fill,
        );
      } else if (kind == 1) {
        // A pipe, the thing he flies through.
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(-s * 0.3, s * 0.1), width: s * 0.55, height: s * 1.5),
              Radius.circular(s * 0.14)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(-s * 0.05, -s * 0.55), width: s * 1.1, height: s * 0.42),
              Radius.circular(s * 0.14)),
          fill,
        );
      } else {
        // A cloud.
        canvas.drawCircle(c + Offset(-s * 0.4, s * 0.1), s * 0.4, fill);
        canvas.drawCircle(c + Offset(s * 0.05, -s * 0.15), s * 0.52, fill);
        canvas.drawCircle(c + Offset(s * 0.5, s * 0.12), s * 0.36, fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(s * 0.05, s * 0.32), width: s * 1.5, height: s * 0.42),
              Radius.circular(s * 0.2)),
          fill,
        );
      }
    } else if (world == 1) {
      if (kind == 0) {
        // A mesa: the canyon's rock tower.
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - s * 0.9, c.dy + s * 0.7)
            ..lineTo(c.dx - s * 0.6, c.dy - s * 0.7)
            ..lineTo(c.dx + s * 0.6, c.dy - s * 0.7)
            ..lineTo(c.dx + s * 0.9, c.dy + s * 0.7)
            ..close(),
          fill,
        );
      } else if (kind == 1) {
        // Stacked rock slabs.
        for (var i = 0; i < 3; i++) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: c + Offset((i.isEven ? -1 : 1) * s * 0.22, s * 0.55 - i * s * 0.55),
                  width: s * (1.5 - i * 0.28),
                  height: s * 0.42),
              Radius.circular(s * 0.12),
            ),
            fill,
          );
        }
      } else {
        // A hard sun with rays.
        canvas.drawCircle(c, s * 0.46, fill);
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          canvas.drawLine(
            c + Offset(math.cos(a), math.sin(a)) * (s * 0.72),
            c + Offset(math.cos(a), math.sin(a)) * (s * 1.05),
            stroke,
          );
        }
      }
    } else {
      if (kind == 0) {
        // A sparkle.
        final p = Path()
          ..moveTo(c.dx, c.dy - s)
          ..quadraticBezierTo(c.dx + s * 0.18, c.dy - s * 0.18, c.dx + s, c.dy)
          ..quadraticBezierTo(c.dx + s * 0.18, c.dy + s * 0.18, c.dx, c.dy + s)
          ..quadraticBezierTo(c.dx - s * 0.18, c.dy + s * 0.18, c.dx - s, c.dy)
          ..quadraticBezierTo(c.dx - s * 0.18, c.dy - s * 0.18, c.dx, c.dy - s)
          ..close();
        canvas.drawPath(p, fill);
      } else if (kind == 1) {
        // A crescent moon.
        final outer = Path()..addOval(Rect.fromCircle(center: c, radius: s * 0.9));
        final inner = Path()..addOval(Rect.fromCircle(center: c + Offset(s * 0.5, -s * 0.25), radius: s * 0.78));
        canvas.drawPath(Path.combine(PathOperation.difference, outer, inner), fill);
      } else {
        // A cloud with a star caught in it.
        canvas.drawCircle(c + Offset(-s * 0.45, s * 0.25), s * 0.36, fill);
        canvas.drawCircle(c + Offset(0, s * 0.05), s * 0.46, fill);
        canvas.drawCircle(c + Offset(s * 0.45, s * 0.28), s * 0.32, fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, s * 0.42), width: s * 1.4, height: s * 0.36),
              Radius.circular(s * 0.18)),
          fill,
        );
        canvas.drawCircle(c + Offset(0, -s * 0.85), s * 0.2, fill);
      }
    }
  }

  @override
  bool shouldRepaint(_NodeArt old) =>
      old.level != level || old.unlocked != unlocked || old.current != current;
}

/// A small bird for the tour map: stands and breathes, then walks with a step
/// cycle and a wing beat while it travels the road.
class _MapBirdPainter extends CustomPainter {
  _MapBirdPainter({
    required this.color,
    required this.beat,
    required this.walking,
    required this.facing,
  });

  final Color color;
  final double beat;
  final bool walking;
  final int facing;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width * 0.26;
    final c = Offset(size.width / 2, size.height * 0.44);
    final dark = Color.lerp(color, Colors.black, 0.35)!;
    final light = Color.lerp(color, Colors.white, 0.55)!;

    canvas.save();
    if (facing < 0) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }

    final step = walking ? math.sin(beat * math.pi * 6) : 0.0;
    final bob = walking ? (math.sin(beat * math.pi * 6).abs() * r * 0.10) : math.sin(beat * math.pi * 2) * r * 0.04;

    // Legs.
    final leg = Paint()
      ..color = const Color(0xFFB45309)
      ..strokeWidth = math.max(1.4, r * 0.16)
      ..strokeCap = StrokeCap.round;
    for (final side in [-1.0, 1.0]) {
      final swing = step * side * r * 0.34;
      canvas.drawLine(
        Offset(c.dx + side * r * 0.16, c.dy + r * 0.52 - bob),
        Offset(c.dx + side * r * 0.16 + swing, c.dy + r * 1.02),
        leg,
      );
    }

    // Tail.
    final tail = Path()
      ..moveTo(c.dx - r * 0.72, c.dy - r * 0.10 - bob)
      ..lineTo(c.dx - r * 1.32, c.dy - r * 0.42 - bob)
      ..lineTo(c.dx - r * 1.24, c.dy + r * 0.12 - bob)
      ..close();
    canvas.drawPath(tail, Paint()..color = dark);

    // Body.
    final body = Rect.fromCenter(center: Offset(c.dx, c.dy - bob), width: r * 1.9, height: r * 1.6);
    canvas.drawOval(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.6, -1),
          end: const Alignment(0.6, 1),
          colors: [light, color, dark],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(body),
    );

    // Wing, beating while it walks.
    final flap = walking ? 0.35 + 0.45 * math.sin(beat * math.pi * 6).abs() : 0.30 + 0.18 * math.sin(beat * math.pi * 2);
    canvas.save();
    canvas.translate(c.dx - r * 0.06, c.dy - r * 0.10 - bob);
    canvas.rotate(-flap);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-r * 0.34, 0), width: r * 1.05, height: r * 0.60),
      Paint()..color = Color.lerp(color, Colors.white, 0.35)!,
    );
    canvas.restore();

    // Head, beak, eye.
    final head = Offset(c.dx + r * 0.66, c.dy - r * 0.62 - bob);
    canvas.drawCircle(head, r * 0.52, Paint()..color = color);
    canvas.drawCircle(head, r * 0.52, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, r * 0.08)
      ..color = Colors.black.withValues(alpha: 0.18));
    final beak = Path()
      ..moveTo(head.dx + r * 0.34, head.dy - r * 0.06)
      ..lineTo(head.dx + r * 0.86, head.dy + r * 0.08)
      ..lineTo(head.dx + r * 0.32, head.dy + r * 0.22)
      ..close();
    canvas.drawPath(beak, Paint()..color = const Color(0xFFF59E0B));
    canvas.drawCircle(Offset(head.dx + r * 0.20, head.dy - r * 0.16), r * 0.15, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(head.dx + r * 0.23, head.dy - r * 0.15), r * 0.08, Paint()..color = const Color(0xFF111827));

    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapBirdPainter old) =>
      old.beat != beat || old.walking != walking || old.facing != facing || old.color != color;
}
