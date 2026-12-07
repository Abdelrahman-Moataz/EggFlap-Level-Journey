import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../models.dart';
import '../save_game.dart';
import '../widgets/ui.dart';
import 'game_screen.dart';

/// World Tour: one continuous path, thirty levels, level 1 at the bottom and
/// level 30 at the top, so the only way to go is up. Each node carries a small
/// scene disc from its world, and the map's backdrop changes as the path
/// climbs from the meadow through the canyon into the nebula.
const int _totalLevels = 30;
const int _levelsPerWorld = 10;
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

class LevelMapScreen extends StatefulWidget {
  const LevelMapScreen({super.key, required this.state});

  final AppState state;

  @override
  State<LevelMapScreen> createState() => _LevelMapScreenState();
}

class _LevelMapScreenState extends State<LevelMapScreen> {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<int> _worldAt = ValueNotifier<int>(0);
  double _viewport = 600;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncWorld);
  }

  @override
  void dispose() {
    _scroll.removeListener(_syncWorld);
    _scroll.dispose();
    _worldAt.dispose();
    super.dispose();
  }

  /// Which world the middle of the screen is showing, for the header chip.
  void _syncWorld() {
    if (!_scroll.hasClients) return;
    final y = _scroll.offset + _viewport * 0.45;
    final index = ((_topPad + (_totalLevels - 1) * _stepY - y) / _stepY).round();
    final level = (index + 1).clamp(1, _totalLevels);
    final w = (level - 1) ~/ _levelsPerWorld;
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
                  child: LayoutBuilder(
                    builder: (context, c) {
                      _viewport = c.maxHeight;
                      final nodes = _layout(c.maxWidth);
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
                              const Positioned(
                                left: 0,
                                right: 0,
                                bottom: 18,
                                child: Center(child: PortfolioBadge(compact: true)),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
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
                final world = kWorlds[w];
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('World Tour',
                        style: TextStyle(fontFamily: 'Fredoka', fontSize: 20, color: Colors.white)),
                    const SizedBox(height: 1),
                    Text(
                      '${world.name.toUpperCase()}  ·  ${w * _levelsPerWorld + 1}-${w * _levelsPerWorld + _levelsPerWorld}',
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

  Widget _node(BuildContext context, int id, SaveGame save) {
    final unlocked = id <= save.highestLevel;
    final stars = save.stars[id] ?? 0;
    final isCurrent = id == save.highestLevel;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Sfx.instance.play('click');
        if (!unlocked) return;
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GameScreen(state: widget.state, level: LevelConfig.forLevel(id), levelId: id),
        ));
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

  Path _path(int upTo) {
    final p = Path()..moveTo(nodes.first.dx, nodes.first.dy);
    for (var i = 1; i < nodes.length; i++) {
      if (i + 1 > upTo) break;
      final prev = nodes[i - 1];
      final cur = nodes[i];
      final midY = (prev.dy + cur.dy) / 2;
      p.cubicTo(prev.dx, midY, cur.dx, midY, cur.dx, cur.dy);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final base = _path(_totalLevels);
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
      final walked = _path(highestLevel);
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

/// The world backdrop: three bands behind the path, meadow at the bottom,
/// canyon in the middle, nebula at the top, with a soft join between them.
class _MapBackground extends CustomPainter {
  _MapBackground({required this.nodes});

  final List<Offset> nodes;

  static const _top = [Color(0xFF3AA0D0), Color(0xFF8A3410), Color(0xFF100B2E)];
  static const _bottom = [Color(0xFF4C9E2C), Color(0xFFF59E0B), Color(0xFF3B2E7E)];

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final join01 = (nodes[9].dy + nodes[10].dy) / 2;
    final join12 = (nodes[19].dy + nodes[20].dy) / 2;
    final bounds = [
      [join01, h],
      [join12, join01],
      [0.0, join12],
    ];
    for (var w = 0; w < 3; w++) {
      final rect = Rect.fromLTRB(0, bounds[w][0], size.width, bounds[w][1]);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_top[w], _bottom[w]],
          ).createShader(rect),
      );
    }
    // Soften the two joins so a world does not end on a hard line.
    void joinBand(double y, int lower, int upper) {
      final rect = Rect.fromLTRB(0, y - 45, size.width, y + 45);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bottom[upper], _top[lower]],
          ).createShader(rect),
      );
    }

    joinBand(join01, 0, 1);
    joinBand(join12, 1, 2);
    _meadow(canvas, size, join01, h);
    _canyon(canvas, size, join12, join01);
    _nebula(canvas, size, 0, join12);
  }

  void _meadow(Canvas canvas, Size size, double top, double bottom) {
    final span = bottom - top;
    final ridge = bottom - span * 0.16;
    final hills = Path()
      ..moveTo(0, bottom)
      ..lineTo(0, ridge);
    const bumps = 7;
    for (var i = 0; i < bumps; i++) {
      final x0 = size.width * i / bumps;
      final x1 = size.width * (i + 1) / bumps;
      hills.quadraticBezierTo((x0 + x1) / 2, ridge - 40 - (i.isEven ? 22 : 0), x1, ridge + (i % 3) * 5);
    }
    hills
      ..lineTo(size.width, bottom)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFF2F6B1B).withValues(alpha: 0.30));
    // A few pipes standing on the ridge, the game's own furniture.
    final pipe = Paint()..color = const Color(0xFF1E4D12).withValues(alpha: 0.35);
    for (var i = 0; i < 3; i++) {
      final x = size.width * (0.18 + i * 0.3);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, ridge - 46, 12, 46), const Radius.circular(3)), pipe);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 4, ridge - 52, 20, 10), const Radius.circular(3)), pipe);
    }
  }

  void _canyon(Canvas canvas, Size size, double top, double bottom) {
    final span = bottom - top;
    final paint = Paint()..color = const Color(0xFF5C1F08).withValues(alpha: 0.26);
    final light = Paint()..color = const Color(0xFF7C2D12).withValues(alpha: 0.24);
    for (var i = 0; i < 4; i++) {
      final w = size.width * (0.22 + (i % 2) * 0.10);
      final x = size.width * (0.02 + i * 0.26);
      final baseY = bottom - span * (0.05 + (i % 3) * 0.03);
      final height = span * (0.20 + (i % 3) * 0.08);
      final mesa = Path()
        ..moveTo(x, baseY)
        ..lineTo(x + w * 0.24, baseY - height)
        ..lineTo(x + w * 0.76, baseY - height)
        ..lineTo(x + w, baseY)
        ..close();
      canvas.drawPath(mesa, i.isEven ? paint : light);
      // A strata line across the mesa face.
      canvas.drawLine(
        Offset(x + w * 0.2, baseY - height * 0.55),
        Offset(x + w * 0.8, baseY - height * 0.55),
        Paint()
          ..color = const Color(0xFF3B1204).withValues(alpha: 0.22)
          ..strokeWidth = 2,
      );
    }
  }

  void _nebula(Canvas canvas, Size size, double top, double bottom) {
    final rnd = math.Random(11);
    for (var i = 0; i < 90; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = top + rnd.nextDouble() * (bottom - top);
      final r = 0.7 + rnd.nextDouble() * 1.3;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = Colors.white.withValues(alpha: 0.30 + rnd.nextDouble() * 0.45),
      );
    }
    // Two soft glows, the nebula itself.
    for (final g in [
      [size.width * 0.28, top + (bottom - top) * 0.32, 90.0],
      [size.width * 0.74, top + (bottom - top) * 0.72, 70.0],
    ]) {
      final rect = Rect.fromCircle(center: Offset(g[0], g[1]), radius: g[2]);
      canvas.drawCircle(
        Offset(g[0], g[1]),
        g[2],
        Paint()
          ..shader = RadialGradient(
            colors: [const Color(0xFFA855F7).withValues(alpha: 0.30), const Color(0xFFA855F7).withValues(alpha: 0.0)],
          ).createShader(rect),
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
    final world = math.min(2, (level - 1) ~/ _levelsPerWorld);
    final theme = kWorlds[world];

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
