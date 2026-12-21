import 'package:flutter/material.dart';

import '../game/environments.dart';

/// The rail: one dot per chapter, bottom to top in the order you climb them, so
/// the first place sits at the bottom and the last at the top. The chapter you are looking at is a gold badge with its number,
/// chapters you have reached are lit, chapters still ahead are dim, and tapping
/// a lit dot jumps the map to that place.
class ChapterRail extends StatefulWidget {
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

  @override
  State<ChapterRail> createState() => _ChapterRailState();
}

class _ChapterRailState extends State<ChapterRail> {
  static const Color _gold = Color(0xFFFFC94D);
  static const double _step = 22;
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _centreOnCurrent());
  }

  @override
  void didUpdateWidget(ChapterRail old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) _centreOnCurrent();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The rail only ever draws the dots near the chapter you are looking at.
  /// With forty-three chapters a column of every dot is taller than the
  /// screen, so it scrolls and keeps itself centred on the current place.
  void _centreOnCurrent() {
    if (!mounted || !_scroll.hasClients) return;
    final fromTop = kChapters.length - 1 - widget.current;
    final target = (fromTop * _step - _scroll.position.viewportDimension / 2 + _step / 2)
        .clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.animateTo(target, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final light = widget.light;
    final current = widget.current;
    final unlocked = widget.unlocked;
    final onPick = widget.onPick;
    final ink = light ? const Color(0xFF100B2E) : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 5),
      decoration: BoxDecoration(
        color: light ? Colors.white.withValues(alpha: 0.40) : Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(22),
      ),
      child: SizedBox(
        width: 28,
        height: 22.0 * kChapters.length,
        child: ListView.builder(
        controller: _scroll,
        itemExtent: _step,
        itemCount: kChapters.length,
        itemBuilder: (context, k) {
          final i = kChapters.length - 1 - k;
          return GestureDetector(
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
            );
        },
        ),
      ),
    );
  }
}
