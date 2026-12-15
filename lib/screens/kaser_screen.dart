import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../models.dart';
import '../save_game.dart';
import '../game/sprites.dart';
import '../widgets/kaser_avatar.dart';
import '../widgets/ui.dart';
import 'game_screen.dart';

/// Daily Kaser Hwa: its own entry, its own bird, its own opening.
/// Nasour belongs to this mode and nothing else, so the mode introduces him
/// before the run instead of dropping the player straight into the sky.
class KaserIntroScreen extends StatefulWidget {
  const KaserIntroScreen({super.key, required this.state});

  final AppState state;

  @override
  State<KaserIntroScreen> createState() => _KaserIntroScreenState();
}

class _KaserIntroScreenState extends State<KaserIntroScreen> {
  @override
  void initState() {
    super.initState();
    // The pack loads behind the first frame; this makes the opening screen
    // paint Nasour even if the player gets here before that finishes.
    // He asked for a line on entering the mode, not only on the first flap.
    Sfx.instance.playTakes('kaser_13_daily_start');
    BirdSprites.loadCharacter('bird_16').then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final today = SaveGame.todayKey();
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
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    ),
                    const Spacer(),
                    const Text('DAILY KASER HWA',
                        style: TextStyle(
                            fontFamily: 'Fredoka',
                            fontSize: 14,
                            letterSpacing: 1.6,
                            color: Colors.white)),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(48),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.30), width: 2),
                ),
                child: const Center(
                  child: KaserAvatar(size: 156),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Nasour',
                style: TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 40,
                    color: Colors.white,
                    height: 1.0,
                    shadows: [Shadow(color: Color(0x33024A6B), offset: Offset(0, 3), blurRadius: 0)]),
              ),
              const SizedBox(height: 6),
              Text(
                'كسر هوا · تحدي النهاردة',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.92)),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 34),
                child: Text(
                  state.save.kaserDone == today
                      ? 'Today is done. The target was met, and the sky is still there.'
                      : 'The world keeps speeding up. Every egg is a brake, every third one is a shield.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85)),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                child: GestureDetector(
                  onTap: () {
                    Sfx.instance.playCycle('click');
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => GameScreen(
                        state: state,
                        level: LevelConfig.kaser(dailySeedFor(today)),
                      ),
                    ));
                  },
                  child: Container(
                    height: 62,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFD24A), Color(0xFFF59E0B)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: kInk, width: 3),
                      boxShadow: const [
                        BoxShadow(color: kInk, offset: Offset(0, 5), blurRadius: 0),
                      ],
                    ),
                    child: const Text('START',
                        style: TextStyle(
                            fontFamily: 'Fredoka',
                            fontSize: 24,
                            letterSpacing: 2,
                            color: kInk)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
