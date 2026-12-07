import 'package:flutter/material.dart';
import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../models.dart';
import '../save_game.dart';
import '../widgets/ui.dart';
import 'level_map_screen.dart';
import 'shop_screen.dart';
import 'game_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  /// PLAY opens the level list (World Tour) rather than dropping straight into
  /// the next level. LEVELS opens the same screen, so there are two doors.
  void _play(BuildContext context) {
    Sfx.instance.play('click');
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => LevelMapScreen(state: state)));
  }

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
              final bird = characterById(save.selected);
              final dailyDone = save.lastDaily == SaveGame.todayKey();
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _SoundButton(state: state),
                        EggPill(count: save.eggs),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          const _Logo(),
                          const SizedBox(height: 16),
                          BirdAvatar(color: bird.color, size: 80),
                          const SizedBox(height: 8),
                          Text(save.name, style: const TextStyle(fontFamily: 'Fredoka', fontSize: 22, color: Colors.white)),
                          Text(
                            '${save.totalStars} / ${LevelConfig.totalLevels * 3} stars',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.85)),
                          ),
                          const SizedBox(height: 18),
                          GameButton(
                            label: save.highestLevel > 1 ? 'PLAY  ·  LEVEL ${save.highestLevel}' : 'PLAY',
                            fontSize: 24,
                            height: 62,
                            onTap: () => _play(context),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: GameButton(
                                  label: 'LEVELS',
                                  color: Colors.white,
                                  textColor: const Color(0xFF0369A1),
                                  onTap: () {
                                    Sfx.instance.play('click');
                                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => LevelMapScreen(state: state)));
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: GameButton(
                                  label: 'SHOP',
                                  color: Colors.white,
                                  textColor: const Color(0xFF0369A1),
                                  onTap: () {
                                    Sfx.instance.play('click');
                                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShopScreen(state: state)));
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          GameButton(
                            label: 'ENDLESS MODE',
                            height: 46,
                            fontSize: 15,
                            color: Colors.white.withValues(alpha: 0.18),
                            textColor: Colors.white,
                            onTap: () {
                              Sfx.instance.play('click');
                              Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => GameScreen(state: state, level: LevelConfig.endless()),
                              ));
                            },
                          ),
                          const SizedBox(height: 8),
                          GameButton(
                            label: dailyDone ? 'DAILY CHALLENGE · DONE TODAY' : 'DAILY CHALLENGE · 25 EGGS',
                            height: 46,
                            fontSize: 14,
                            color: Colors.white.withValues(alpha: 0.18),
                            textColor: Colors.white,
                            onTap: () {
                              Sfx.instance.play('click');
                              Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => GameScreen(
                                  state: state,
                                  level: LevelConfig.daily(dailySeedFor(SaveGame.todayKey())),
                                  daily: true,
                                ),
                              ));
                            },
                          ),
                          const SizedBox(height: 18),
                          const PortfolioBadge(),
                          const SizedBox(height: 8),
                          const LookersHubBadge(),
                          const SizedBox(height: 12),
                          Text(
                            save.endlessBest > 0
                                ? 'Endless best: ${save.endlessBest} pipes'
                                : 'Made with Flutter · plays in the browser and on Android',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.7)),
                          ),
                        ],
                      ),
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

class _SoundButton extends StatelessWidget {
  const _SoundButton({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final on = state.save.sound;
    return GestureDetector(
      onTap: () {
        Sfx.instance.enabled = !on;
        state.toggleSound();
        if (!on) Sfx.instance.play('click');
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(999)),
        child: Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: Colors.white, size: 20),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          children: [
            Text(
              'EGGQUEST',
              style: TextStyle(
                fontFamily: 'Fredoka',
                fontSize: 44,
                letterSpacing: 1,
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 10
                  ..color = const Color(0x59207CA8),
              ),
            ),
            const Text(
              'EGGQUEST',
              style: TextStyle(fontFamily: 'Fredoka', fontSize: 44, letterSpacing: 1, color: Colors.white),
            ),
          ],
        ),
        const Text(
          '(EggFlap Level Journey)',
          style: TextStyle(fontFamily: 'Fredoka', fontSize: 16, color: kYellow, letterSpacing: 0.4),
        ),
        const SizedBox(height: 4),
        Text(
          'FLAPPY ADVENTURE',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 3, color: Colors.white.withValues(alpha: 0.8)),
        ),
      ],
    );
  }
}
