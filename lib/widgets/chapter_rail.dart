import 'package:flutter/material.dart';

import '../game/environments.dart';

/// The rail: one dot per chapter, bottom to top in the order you climb them, so
/// the first place sits at the bottom and the last at the top. The chapter you are looking at is a gold badge with its number,
/// chapters you have reached are lit, chapters still ahead are dim, and tapping
/// a lit dot jumps the map to that place.
class ChapterRail extends StatelessWidget {
  const ChapterRail({
    super.key,
    required this.current,
    required this.unlocked,
    required this.onPick,
    this.light = true,
  });

  /// Chapter index the map is showing right now.
  final int current;

  /// Highest chapter index the player has unlocked.
  final int unlocked;

  final ValueChanged<int> onPick;

  /// True on pale skies, where the rail needs dark ink.
  final bool light;

  static const Color _gold = Color(0xFFFFC94D);

  @override
  Widget build(BuildContext context) {
    final ink = light ? const Color(0xFF100B2E) : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 5),
      decoration: BoxDecoration(
        color: light ? Colors.white.withValues(alpha: 0.40) : Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final i in List<int>.generate(kChapters.length, (k) => kChapters.length - 1 - k))
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onPick(i),
              child: SizedBox(
                height: 22,
                width: 28,
                child: Center(
                  child: i == current
                      ? Container(
                          width: 19,
                          height: 19,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: _gold),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontFamily: 'Fredoka',
                              fontSize: 11,
                              height: 1,
                              color: ink,
                            ),
                          ),
                        )
                      : Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i <= unlocked ? ink.withValues(alpha: 0.72) : ink.withValues(alpha: 0.22),
                          ),
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
