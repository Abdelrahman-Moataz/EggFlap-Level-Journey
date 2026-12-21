import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../models.dart';
import '../save_game.dart';
import '../widgets/ui.dart';
import 'profile_screen.dart';
import 'level_map_screen.dart';
import 'games_screen.dart';
import 'kaser_screen.dart';
import 'shop_screen.dart';
import 'game_screen.dart';
import '../widgets/about_sheet.dart';
import '../widgets/reminders_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  /// PLAY opens the level list (World Tour) rather than dropping straight into
  /// the next level. LEVELS opens the same screen, so there are two doors.
  Future<void> _play(BuildContext context) async {
    Sfx.instance.playCycle('click');
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LevelMapScreen(state: state)));
    if (context.mounted) await askReminders(context, state);
  }

  void _shop(BuildContext context) {
    Sfx.instance.playCycle('click');
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShopScreen(state: state)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5EC8F8), Color(0xFF38BDF8), kSkyBottom, Color(0xFF0369A1)],
            stops: [0, 0.3, 0.66, 1],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -120,
              left: -80,
              right: -80,
              child: IgnorePointer(
                child: Container(
                  height: 420,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: 0.75,
                      colors: [Colors.white.withValues(alpha: 0.30), Colors.white.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: AnimatedBuilder(
                animation: state,
                builder: (context, _) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (context.mounted) unawaited(askReminders(context, state));
                  });
                  final save = state.save;
                  final bird = characterById(state.flyingBird);
                  final dailyDone = save.lastDaily == SaveGame.todayKey();
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _SoundButton(state: state),
                            // The build sits at the top, in sight without a
                            // scroll, because that is where he looks for it.
                            const _BuildChip(),
                            EggPill(count: save.eggs),
                          ],
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(builder: (context, box) {
                          return SingleChildScrollView(
                          // A phone browser draws its own toolbar over the
                          // bottom of the page and Flutter never sees it, so
                          // the last rows sit above a strip of empty space
                          // rather than under Safari's buttons.
                          padding: EdgeInsets.fromLTRB(
                            20,
                            4,
                            20,
                            16 + (kIsWeb ? 96 : 0) + MediaQuery.of(context).viewPadding.bottom,
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: box.maxHeight - 20),
                            child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Column(children: [
                              const _Logo(),
                              const SizedBox(height: 16),
                              _FlyerCard(save: save, bird: bird),
                              const SizedBox(height: 18),
                              _PlayButton(onTap: () => _play(context)),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _Tile(
                                      label: 'LEVELS',
                                      icon: Icons.map_rounded,
                                      tint: const Color(0xFF0EA5E9),
                                      onTap: () => _play(context),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _Tile(
                                      label: 'SHOP',
                                      icon: Icons.storefront_rounded,
                                      tint: const Color(0xFFF59E0B),
                                      onTap: () => _shop(context),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MiniTile(
                                      label: 'ENDLESS',
                                      icon: Icons.all_inclusive_rounded,
                                      onTap: () {
                                        Sfx.instance.playCycle('click');
                                        Navigator.of(context).push(MaterialPageRoute(
                                          builder: (_) => GameScreen(state: state, level: LevelConfig.endless()),
                                        ));
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _MiniTile(
                                      label: dailyDone ? 'DAILY · DONE' : 'DAILY · 25 EGGS',
                                      icon: dailyDone ? Icons.check_circle_rounded : Icons.calendar_month_rounded,
                                      onTap: () {
                                        Sfx.instance.playCycle('click');
                                        Navigator.of(context).push(MaterialPageRoute(
                                          builder: (_) => GameScreen(
                                            state: state,
                                            level: LevelConfig.daily(dailySeedFor(SaveGame.todayKey())),
                                            daily: true,
                                          ),
                                        ));
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _KaserTile(
                                onTap: () {
                                  Sfx.instance.playCycle('click');
                                  Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => KaserIntroScreen(state: state),
                                  ));
                                },
                              ),
                              const SizedBox(height: 10),
                              _MiniTile(
                                label: 'GAMES ROOM',
                                icon: Icons.sports_esports_rounded,
                                onTap: () {
                                  Sfx.instance.playCycle('click');
                                  Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => GamesScreen(state: state),
                                  ));
                                },
                              ),
                              const SizedBox(height: 12),
                              _StatsRow(save: save, state: state),
                              ]),
                              const SizedBox(height: 22),
                              Column(children: [
                                const LookersHubBadge(compact: true, soft: true),
                                const SizedBox(height: 4),
                                const _BirdCredit(),
                                const SizedBox(height: 10),
                                _ProfilePill(state: state),
                                const SizedBox(height: 14),
                                Text(
                                  save.endlessBest > 0
                                      ? 'Endless best: ${save.endlessBest} pipes'
                                      : 'Made with Flutter · plays in the browser and on Android',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.75)),
                                ),
                              ]),
                            ],
                          ),
                          ),
                          );
                        }),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoundButton extends StatelessWidget {
  const _SoundButton({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    // On iPhone the game is silent by rule, so the button says so instead of
    // offering a switch that could not do anything.
    final silent = Sfx.instance.platformMuted;
    final on = state.save.sound && !silent;
    return GestureDetector(
      onTap: silent
          ? null
          : () {
              Sfx.instance.enabled = !on;
              state.toggleSound();
              if (!on) Sfx.instance.playCycle('click');
            },
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.22),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), offset: const Offset(0, 4), blurRadius: 10)],
        ),
        child: Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: Colors.white, size: 21),
      ),
    );
  }
}

/// Solid dark bridges across the seam between each pair of letters. The letters
/// are drawn with a thick round outline, and where two of those outlines come
/// close they can leave a thin channel of sky between them. These bridges sit
/// behind the letters and close every seam, without touching the Q's counter.
class _LogoJoins extends CustomPainter {
  const _LogoJoins(this.style);

  final TextStyle style;

  static const String _word = 'EGGQUEST';
  static const Color _ink = Color(0xFF0C4A6E);

  @override
  void paint(Canvas canvas, Size size) {
    final tp = TextPainter(
      text: TextSpan(text: _word, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final line = tp.computeLineMetrics().first;
    final fs = style.fontSize ?? 46;
    // Fredoka's cap height is 0.69 em; the outline adds half its 16px width.
    final top = line.baseline - fs * 0.69 - 8 + 5;
    final bottom = line.baseline + 9;
    final paint = Paint()..color = _ink;
    for (var i = 1; i < _word.length; i++) {
      final x = tp.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dx;
      canvas.drawRect(Rect.fromLTRB(x - 16, top, x + 16, bottom), paint);
      // Two round letter tops meet in a V that is widest at the very top; fill it.
      final wedge = Path()
        ..moveTo(x - 16, top)
        ..lineTo(x + 16, top)
        ..lineTo(x, top + 20)
        ..close();
      canvas.drawPath(wedge, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(fontFamily: 'Fredoka', fontSize: 46, letterSpacing: -1);
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Transform.translate(
              offset: const Offset(0, 7),
              child: const Text('EGGQUEST',
                  style: TextStyle(fontFamily: 'Fredoka', fontSize: 46, letterSpacing: -1, color: Color(0x400F172A))),
            ),
            // 26px of outline is the width where the round letter tops of every
            // neighbouring pair finally overlap: no sky between any two letters,
            // and the Q's counter stays the only hole in the mark.
            CustomPaint(
              painter: _LogoJoins(base),
              child: Text(
              'EGGQUEST',
              style: base.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 16
                  ..strokeJoin = StrokeJoin.round
                  ..color = const Color(0xFF0C4A6E),
                ),
              ),
            ),
            const Text('EGGQUEST', style: TextStyle(fontFamily: 'Fredoka', fontSize: 46, letterSpacing: -1, color: Colors.white)),
          ],
        ),
        if (kTestNoSave) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x33F59E0B),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: kYellow.withValues(alpha: 0.7)),
            ),
            child: const Text(
              'TEST BUILD · nothing here is saved',
              style: TextStyle(
                  fontFamily: 'Fredoka',
                  fontSize: 12,
                  color: kYellow,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0x2E0C4A6E),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: const Text(
            '(EggFlap Level Journey)',
            style: TextStyle(fontFamily: 'Fredoka', fontSize: 13, color: kYellow, letterSpacing: 0.3),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'FLAPPY ADVENTURE',
          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 3.4, color: Colors.white.withValues(alpha: 0.82)),
        ),
      ],
    );
  }
}

/// The player's badge: who is flying, how many stars are banked.
class _FlyerCard extends StatelessWidget {
  const _FlyerCard({required this.save, required this.bird});

  final SaveGame save;
  final CharacterData bird;

  @override
  Widget build(BuildContext context) {
    final maxStars = LevelConfig.totalLevels * 3;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: 0.28), Colors.white.withValues(alpha: 0.12)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.38), width: 1.5),
        boxShadow: [BoxShadow(color: const Color(0x33024A6B), offset: const Offset(0, 10), blurRadius: 20)],
      ),
      child: Row(
        children: [
          BirdAvatar(color: bird.color, asset: bird.asset, id: bird.id, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        save.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: 'Fredoka', fontSize: 18, color: Colors.white),
                      ),
                    ),
                    const Icon(Icons.star_rounded, color: kYellow, size: 16),
                    const SizedBox(width: 3),
                    Text(
                      '${save.totalStars}/$maxStars',
                      style: const TextStyle(fontFamily: 'Fredoka', fontSize: 13, color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${bird.name} · ${bird.perk}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.85)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayButton extends StatefulWidget {
  const _PlayButton({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final depth = _down ? 2.0 : 7.0;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        height: 68,
        margin: EdgeInsets.only(top: 7 - depth),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFDE68A), kYellow, Color(0xFFF59E0B)],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 2),
          boxShadow: [
            BoxShadow(color: const Color(0xFFB45309), offset: Offset(0, depth), blurRadius: 0),
            BoxShadow(color: Colors.black.withValues(alpha: 0.18), offset: const Offset(0, 12), blurRadius: 22),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF7C2D12)),
              child: const Icon(Icons.play_arrow_rounded, color: Color(0xFFFDE68A), size: 26),
            ),
            const SizedBox(width: 12),
            const Text(
              'PLAY',
              style: TextStyle(fontFamily: 'Fredoka', fontSize: 28, letterSpacing: 2.5, color: Color(0xFF7C2D12)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.icon, required this.tint, required this.onTap});

  final String label;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: const Color(0x33024A6B), offset: const Offset(0, 5), blurRadius: 0),
            BoxShadow(color: Colors.black.withValues(alpha: 0.10), offset: const Offset(0, 8), blurRadius: 14),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: tint.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 18, color: tint),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontFamily: 'Fredoka', fontSize: 17, letterSpacing: 0.8, color: Color(0xFF0F172A)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Daily Kaser Hwa sits on its own, full width, because it is a mode and not
/// a side game: Nasour, his own opening, his own run.
class _KaserTile extends StatelessWidget {
  const _KaserTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFD24A), Color(0xFFF59E0B)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: kInk, width: 3),
          boxShadow: const [BoxShadow(color: kInk, offset: Offset(0, 4), blurRadius: 0)],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.speed_rounded, size: 20, color: kInk),
            const SizedBox(width: 8),
            const Text('DAILY KASER HWA',
                style: TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 16,
                    letterSpacing: 1.2,
                    color: kInk)),
            const SizedBox(width: 8),
            Text('كسر هوا',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: kInk.withValues(alpha: 0.75))),
          ],
        ),
      ),
    );
  }
}

class _MiniTile extends StatelessWidget {
  const _MiniTile({required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: Colors.white.withValues(alpha: 0.9)),
            const SizedBox(width: 7),
            Text(
              label,
              style: const TextStyle(fontFamily: 'Fredoka', fontSize: 13, letterSpacing: 0.9, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.save, required this.state});

  final SaveGame save;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    // Counted the way the aviary counts them, so a `?birds=all` visit shows the
    // same fifteen birds here as it does there.
    final birds = kCharacters.where((c) => state.owns(c.id)).length;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Expanded(child: _Stat(icon: Icons.flag_rounded, value: '${save.highestLevel}/${LevelConfig.totalLevels}', label: 'LEVEL')),
          Container(width: 1, height: 26, color: Colors.white.withValues(alpha: 0.22)),
          Expanded(child: _Stat(icon: Icons.pets_rounded, value: '$birds/${kCharacters.length}', label: 'BIRDS')),
          Container(width: 1, height: 26, color: Colors.white.withValues(alpha: 0.22)),
          Expanded(child: _Stat(icon: Icons.all_inclusive_rounded, value: '${save.endlessBest}', label: 'ENDLESS')),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.85)),
            const SizedBox(width: 5),
            Text(value, style: const TextStyle(fontFamily: 'Fredoka', fontSize: 15, color: Colors.white)),
          ],
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: Colors.white.withValues(alpha: 0.7)),
        ),
      ],
    );
  }
}

/// The quiet door to the profile shelf: small, outlined, always at the bottom.
class _ProfilePill extends StatelessWidget {
  const _ProfilePill({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Sfx.instance.playCycle('click');
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfileScreen(state: state)));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.38)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_outline_rounded, size: 16, color: Colors.white.withValues(alpha: 0.92)),
            const SizedBox(width: 7),
            Text('Profile',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: Colors.white.withValues(alpha: 0.92))),
            const SizedBox(width: 3),
            Icon(Icons.chevron_right_rounded, size: 16, color: Colors.white.withValues(alpha: 0.7)),
          ],
        ),
      ),
    );
  }
}

/// The bird art credit, on home with the other credits. Tapping it opens the
/// about sheet, which names the author, the licence and both links: the green
/// and fat birds are OGA-BY 3.0 and need that credit to stay visible.
class _BirdCredit extends StatelessWidget {
  const _BirdCredit();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showAboutSheet(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          'Bird sprites: Bevouliin \u00b7 CC0 / CC BY 4.0',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.62),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}


/// The build the page is actually serving, in the flow of the page so it never
/// sits on top of anything. The number comes from version.json, which the
/// deploy stamps, not from a constant in the source that goes stale.
class _BuildChip extends StatefulWidget {
  const _BuildChip();

  @override
  State<_BuildChip> createState() => _BuildChipState();
}

class _BuildChipState extends State<_BuildChip> {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    // The build id arrives from version.json a moment after the first frame,
    // so the chip looks for it for a few seconds and then stops.
    var ticks = 0;
    _poll = Timer.periodic(const Duration(milliseconds: 300), (t) {
      ticks++;
      if (!mounted) {
        t.cancel();
        return;
      }
      if (Sfx.instance.buildId.isNotEmpty || ticks > 20) {
        t.cancel();
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = Sfx.instance.buildId;
    final label = id.isEmpty ? kBuildLabel : id;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'build $label',
          style: TextStyle(
            fontFamily: 'Fredoka',
            fontSize: 10.5,
            letterSpacing: 0.4,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ),
    );
  }
}
