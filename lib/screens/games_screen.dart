import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import 'puzzle_screen.dart';
import 'racer_screen.dart';
import 'sort_screen.dart';

/// The Games Room: three side games, played on rounds earned in the tour.
///
/// Every ten levels cleared hands over one round, and he chooses which of the
/// three to spend it on. A round is only spent when a round is won, so a loss
/// costs nothing and can be retried straight away. Each game keeps its own
/// level and climbs it one win at a time.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key, required this.state});

  final AppState state;

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  AppState get state => widget.state;

  Future<void> _play(String id, Widget Function(int level) build) async {
    final level = state.gameLevel(id);
    Sfx.instance.playCycle('click');
    final won = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => build(level)),
    );
    if (!mounted) return;
    if (won == true) {
      await state.winRound(id);
      if (!mounted) return;
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final rounds = state.roundsInHand;
    final open = rounds > 0;
    return Scaffold(
      backgroundColor: const Color(0xFF0EA5E9),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                  const Text('The Games Room',
                      style: TextStyle(fontFamily: 'Fredoka', fontSize: 22, color: Colors.white)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(
                kFreeRounds > 0
                    ? 'Preview build: $kFreeRounds rounds in hand, so every game can be tried.'
                    : open
                        ? 'One round per ten levels. Win and the round is spent; lose and it costs nothing.'
                        : 'One round per ten levels. Next one at level ${state.nextRoundLevel}.',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: open ? kYellow.withValues(alpha: 0.95) : Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(open ? Icons.confirmation_number_rounded : Icons.lock_clock_rounded,
                        color: open ? kInk : Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      open
                          ? (rounds == 1 ? '1 round to play' : '$rounds rounds to play')
                          : 'No rounds in hand',
                      style: TextStyle(
                        color: open ? kInk : Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    if (open)
                      Text('level ${state.save.highestLevel}',
                          style: TextStyle(color: kInk.withValues(alpha: 0.65), fontSize: 11)),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  _GameCard(
                    title: 'Night Run',
                    blurb: 'A top-down racer. Three lanes, traffic and a tank that drains.',
                    icon: Icons.directions_car_rounded,
                    tint: const Color(0xFF38BDF8),
                    level: state.gameLevel('racer'),
                    goal: 'reach ${RacerScreen.targetFor(state.gameLevel('racer'))} m',
                    pay: '1 egg per 100 m, +20 for a full kilometre',
                    open: open,
                    nextAt: state.nextRoundLevel,
                    onPlay: () => _play('racer', (l) => RacerScreen(state: state, level: l)),
                  ),
                  const SizedBox(height: 14),
                  _GameCard(
                    title: 'Block Puzzle',
                    blurb: 'Ten wide, sixteen tall. Falling shapes, full rows, keep the board alive.',
                    icon: Icons.grid_view_rounded,
                    tint: const Color(0xFFA78BFA),
                    level: state.gameLevel('puzzle'),
                    goal: 'clear ${PuzzleScreen.targetFor(state.gameLevel('puzzle'))} lines',
                    pay: '1 egg per line, +15 for ten lines',
                    open: open,
                    nextAt: state.nextRoundLevel,
                    onPlay: () => _play('puzzle', (l) => PuzzleScreen(state: state, level: l)),
                  ),
                  const SizedBox(height: 14),
                  _GameCard(
                    title: 'Egg Sort',
                    blurb: 'Coloured eggs stacked in tubes. Pour them until every tube holds one colour.',
                    icon: Icons.science_rounded,
                    tint: const Color(0xFF34D399),
                    level: state.gameLevel('sort'),
                    goal: 'sort every tube',
                    pay: '1 egg per tube sorted, +15 for finishing the board',
                    open: open,
                    nextAt: state.nextRoundLevel,
                    onPlay: () => _play('sort', (l) => SortScreen(state: state, level: l)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.title,
    required this.blurb,
    required this.icon,
    required this.tint,
    required this.level,
    required this.goal,
    required this.pay,
    required this.open,
    required this.nextAt,
    required this.onPlay,
  });

  final String title;
  final String blurb;
  final IconData icon;
  final Color tint;
  final int level;
  final String goal;
  final String pay;
  final bool open;
  final int nextAt;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: open ? 1 : 0.72,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: tint.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: tint, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title,
                      style: const TextStyle(fontFamily: 'Fredoka', fontSize: 20, color: kInk)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: kInk.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(999)),
                  child: Text('Level $level',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: kInk.withValues(alpha: 0.7))),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(blurb, style: TextStyle(fontSize: 12.5, height: 1.35, color: kInk.withValues(alpha: 0.68))),
            const SizedBox(height: 8),
            Text('Goal: $goal',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F766E))),
            const SizedBox(height: 2),
            Text(pay, style: TextStyle(fontSize: 11, color: kInk.withValues(alpha: 0.55))),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton(
                onPressed: open ? onPlay : null,
                style: FilledButton.styleFrom(
                  backgroundColor: tint,
                  disabledBackgroundColor: kInk.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  open ? 'Play' : 'Next round at level $nextAt',
                  style: TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 15,
                    color: open ? Colors.white : kInk.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
