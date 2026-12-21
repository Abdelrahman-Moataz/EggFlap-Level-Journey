import 'package:flutter/material.dart';

import '../app_state.dart';
import '../brand.dart';
import '../models.dart';
import '../widgets/ui.dart';
import 'boss_screen.dart';

/// The monster side of the roster: every boss in the tour, in the order he
/// meets them, dark until he has cleared that level and lit once he has.
///
/// It reads the same [SaveGame.bossesBeaten] list the map does, so a real win
/// on the boss stage lights the row here with nothing else to keep in step.
class MonstersList extends StatelessWidget {
  const MonstersList({super.key, required this.state});

  final AppState state;

  /// Every boss level, in order: 30, 60 ... and the finale when it has one.
  static List<int> levels() {
    final out = <int>[];
    for (var id = 30; id <= LevelConfig.totalLevels; id += 30) {
      out.add(id);
    }
    final last = LevelConfig.totalLevels;
    if (kBossOnFinalLevel && last % 30 != 0) out.add(last);
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final save = state.save;
    final all = levels();
    final beaten = all.where(save.bossesBeaten.contains).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            '$beaten of ${all.length} monsters beaten',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 26),
            children: [
              for (final level in all)
                _MonsterCard(
                  level: level,
                  beaten: save.bossesBeaten.contains(level),
                  lost: save.bossesLost.contains(level),
                ),
              const SizedBox(height: 6),
              Text(
                'Beat a monster on its level to light it up here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonsterCard extends StatelessWidget {
  const _MonsterCard({required this.level, required this.beaten, required this.lost});

  final int level;
  final bool beaten;
  final bool lost;

  @override
  Widget build(BuildContext context) {
    final id = BossScreen.spriteFor(level);
    final name = BossScreen.spriteNameFor(level);
    final title = BossScreen.nameFor(level);
    final power = BossScreen.hitsFor(level);
    final shots = BossScreen.shotsFor(level);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: beaten ? Border.all(color: const Color(0xFF22C55E), width: 2.5) : null,
        boxShadow: [
          BoxShadow(color: const Color(0x26024A6B), offset: const Offset(0, 5), blurRadius: 0),
          BoxShadow(color: Colors.black.withValues(alpha: 0.10), offset: const Offset(0, 7), blurRadius: 12),
        ],
      ),
      child: Row(
        children: [
          Semantics(
            label: name,
            image: true,
            child: Container(
              width: 64,
              height: 64,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: beaten
                      ? [const Color(0xFF0B1020).withValues(alpha: 0.28), const Color(0xFF0B1020).withValues(alpha: 0.10)]
                      : [const Color(0xFF0B1020).withValues(alpha: 0.12), const Color(0xFF0B1020).withValues(alpha: 0.04)],
                ),
              ),
              child: Center(
                child: IdleBody(
                  id: id,
                  size: 60,
                  child: BirdFlapAvatar(id: id, size: 58, dim: !beaten),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontFamily: 'Fredoka', fontSize: 18, color: kInk),
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.flag_rounded, size: 12, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 4),
                    Text(
                      'Level $level',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                    ),
                    const SizedBox(width: 10),
                    const Icon(Icons.favorite_rounded, size: 12, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 4),
                    Text(
                      'Power $power',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          beaten
              ? const _Chip(label: 'BEATEN', color: Color(0xFF22C55E), icon: Icons.check_rounded)
              : _Chip(
                  label: lost ? 'BEAT IT' : 'LOCKED',
                  color: const Color(0xFFE2E8F0),
                  textColor: const Color(0xFF64748B),
                  icon: lost ? Icons.lock_open_rounded : Icons.lock_rounded,
                ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color, this.textColor, this.icon});

  final String label;
  final Color color;
  final Color? textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) Icon(icon, size: 12, color: textColor ?? Colors.white),
          if (icon != null) const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: textColor ?? Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
