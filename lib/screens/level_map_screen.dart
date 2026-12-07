import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../models.dart';
import '../save_game.dart';
import '../widgets/ui.dart';
import 'game_screen.dart';

/// World Tour: a winding path through each world, one node per level, the way
/// a level map reads in games like Candy Crush. Three worlds and thirty levels,
/// unchanged - only the shape of the screen.
class LevelMapScreen extends StatelessWidget {
  const LevelMapScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF38BDF8), kSkyBottom, Color(0xFF0284C7)],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: state,
            builder: (context, _) {
              final save = state.save;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        ),
                        const Expanded(
                          child: Text('World Tour',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: 'Fredoka', fontSize: 22, color: Colors.white)),
                        ),
                        EggPill(count: save.eggs),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        for (var w = 0; w < kWorlds.length; w++) _WorldSection(worldIndex: w, state: state),
                        const SizedBox(height: 8),
                        const Center(child: PortfolioBadge(compact: true)),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WorldSection extends StatelessWidget {
  const _WorldSection({required this.worldIndex, required this.state});

  final int worldIndex;
  final AppState state;

  static const int levelsPerWorld = 10;
  static const double nodeRadius = 25;
  static const double stepY = 92;

  /// Node centres for one world: a snake down the screen, left and right of
  /// the middle, so the eye follows a path instead of scanning a grid.
  static List<Offset> _nodes(double width) {
    final out = <Offset>[];
    for (var i = 0; i < levelsPerWorld; i++) {
      final x = width * 0.5 + math.sin(i * 1.05 + 0.55) * (width * 0.29);
      final y = nodeRadius + 8 + i * stepY;
      out.add(Offset(x, y));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final world = kWorlds[worldIndex];
    final save = state.save;
    // The world he is in right now: marked lightly, and its tagline gives way
    // to "YOU ARE HERE" so the card he should look at is obvious.
    final isHere = worldIndex == (save.highestLevel - 1) ~/ 10;
    final height = stepY * (levelsPerWorld - 1) + nodeRadius * 2 + 16;
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: isHere ? 0.24 : 0.16),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isHere ? kYellow.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.25),
          width: isHere ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(world.name, style: const TextStyle(fontFamily: 'Fredoka', fontSize: 18, color: Colors.white)),
              Text(isHere ? 'YOU ARE HERE' : world.tagline.toUpperCase(),
                  style: TextStyle(
                    fontSize: 9,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                    color: isHere ? kYellow : Colors.white.withValues(alpha: 0.75),
                  )),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final nodes = _nodes(constraints.maxWidth);
              return SizedBox(
                height: height,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _PathPainter(nodes: nodes, highestLevel: save.highestLevel),
                      ),
                    ),
                    for (var i = 0; i < levelsPerWorld; i++)
                      Positioned(
                        left: nodes[i].dx - nodeRadius,
                        top: nodes[i].dy - nodeRadius,
                        child: _levelNode(context, worldIndex * levelsPerWorld + i + 1, save),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _levelNode(BuildContext context, int id, SaveGame save) {
    final unlocked = id <= save.highestLevel;
    final stars = save.stars[id] ?? 0;
    final isCurrent = id == save.highestLevel;
    final cleared = id < save.highestLevel;
    return GestureDetector(
      onTap: () {
        Sfx.instance.play('click');
        if (!unlocked) return;
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GameScreen(state: state, level: LevelConfig.forLevel(id), levelId: id),
        ));
      },
      child: Container(
        width: nodeRadius * 2,
        height: nodeRadius * 2,
        decoration: BoxDecoration(
          color: !unlocked
              ? Colors.white.withValues(alpha: 0.22)
              : isCurrent
                  ? kYellow
                  : Colors.white,
          shape: BoxShape.circle,
          border: isCurrent ? Border.all(color: Colors.white, width: 3) : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: unlocked ? 0.18 : 0.08),
              offset: const Offset(0, 3),
              blurRadius: 0,
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (unlocked)
              Text('$id',
                  style: TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 17,
                    height: 1.0,
                    color: isCurrent ? const Color(0xFF7C2D12) : const Color(0xFF0369A1),
                  ))
            else
              Icon(Icons.lock_rounded, size: 15, color: Colors.white.withValues(alpha: 0.65)),
            if (unlocked)
              StarRow(stars: cleared || stars > 0 ? stars : 0, size: 7)
            else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// The path itself: a smooth line threaded through the nodes, walked part warm,
/// the road ahead pale.
class _PathPainter extends CustomPainter {
  _PathPainter({required this.nodes, required this.highestLevel});

  final List<Offset> nodes;
  final int highestLevel;

  @override
  void paint(Canvas canvas, Size size) {
    if (nodes.length < 2) return;
    final base = Path()..moveTo(nodes.first.dx, nodes.first.dy);
    for (var i = 1; i < nodes.length; i++) {
      final prev = nodes[i - 1];
      final cur = nodes[i];
      final midY = (prev.dy + cur.dy) / 2;
      base.cubicTo(prev.dx, midY, cur.dx, midY, cur.dx, cur.dy);
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.28);
    canvas.drawPath(base, paint);

    // The walked stretch: from the first node to the current one.
    final walked = Path()..moveTo(nodes.first.dx, nodes.first.dy);
    for (var i = 1; i < nodes.length; i++) {
      final level = i + 1;
      if (level > highestLevel) break;
      final prev = nodes[i - 1];
      final cur = nodes[i];
      final midY = (prev.dy + cur.dy) / 2;
      walked.cubicTo(prev.dx, midY, cur.dx, midY, cur.dx, cur.dy);
    }
    if (highestLevel > 1) {
      canvas.drawPath(
        walked,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..color = kYellow.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) => old.highestLevel != highestLevel || old.nodes != nodes;
}
