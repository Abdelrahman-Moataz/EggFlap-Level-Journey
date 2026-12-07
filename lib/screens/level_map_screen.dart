import 'package:flutter/material.dart';
import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../models.dart';
import '../save_game.dart';
import '../widgets/ui.dart';
import 'game_screen.dart';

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

  @override
  Widget build(BuildContext context) {
    final world = kWorlds[worldIndex];
    final save = state.save;
    // The world he is in right now: marked lightly, and its tagline gives way
    // to "YOU ARE HERE" so the card he should look at is obvious.
    final isHere = worldIndex == (save.highestLevel - 1) ~/ 10;
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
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
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 5,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              for (var i = 0; i < 10; i++) _levelButton(context, worldIndex * 10 + i + 1, save),
            ],
          ),
        ],
      ),
    );
  }

  Widget _levelButton(BuildContext context, int id, SaveGame save) {
    final unlocked = id <= save.highestLevel;
    final stars = save.stars[id] ?? 0;
    final isCurrent = id == save.highestLevel;
    return GestureDetector(
      onTap: () {
        Sfx.instance.play('click');
        if (!unlocked) return;
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GameScreen(state: state, level: LevelConfig.forLevel(id), levelId: id),
        ));
      },
      child: Container(
        decoration: BoxDecoration(
          color: !unlocked ? Colors.white.withValues(alpha: 0.25) : (isCurrent ? kYellow : Colors.white),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), offset: const Offset(0, 3), blurRadius: 0)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (unlocked)
              Text('$id',
                  style: TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 18,
                    color: isCurrent ? const Color(0xFF7C2D12) : const Color(0xFF0369A1),
                  ))
            else
              Icon(Icons.lock_rounded, size: 16, color: Colors.white.withValues(alpha: 0.6)),
            if (unlocked) StarRow(stars: stars, size: 9) else const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
