import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../game/engine.dart';
import '../game/painter.dart';
import '../models.dart';
import '../save_game.dart';
import '../widgets/fps_overlay.dart';
import '../widgets/ui.dart';

/// The play screen: canvas + HUD + the ready/dead/clear/pause overlays.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.state,
    required this.level,
    this.levelId,
    this.daily = false,
  });

  final AppState state;
  final LevelConfig level;
  final int? levelId; // null for endless and daily runs
  final bool daily;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  late final EggGame game;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  bool _paused = false;
  bool _fpsOn = false;
  bool _showDead = false;
  bool _showClear = false;
  bool _showHint = true;
  int _stars = 0;
  int _bonus = 0;
  int _best = 0;

  bool get _endless => widget.levelId == null && !widget.daily;

  @override
  void initState() {
    super.initState();
    final character = characterById(widget.state.save.selected);
    game = EggGame(
      level: widget.level,
      character: character,
      perk: Perk.forKey(character.perkKey),
      endless: _endless,
      seed: widget.daily ? dailySeedFor(SaveGame.todayKey()) : null,
    );
    game.onEvent = _onEvent;
    _ticker = createTicker(_tick)..start();
    Sfx.instance.init();
    // The run is live the moment the screen opens: no ready card to dismiss.
    game.beginNow();
    _hideHintLater();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1000000.0;
    _last = elapsed;
    if (_paused) return;
    game.update(dt.clamp(0.0, 0.1));
    setState(() {});
  }

  void _onEvent(String type, Map<String, dynamic> data) {
    switch (type) {
      case 'flap':
        Sfx.instance.play('flap');
        break;
      case 'start':
        if (!widget.state.save.seenTutorial) {
          widget.state.save.seenTutorial = true;
          widget.state.save.save();
        }
        break;
      case 'point':
        Sfx.instance.play('point');
        break;
      case 'egg':
        Sfx.instance.play('egg');
        break;
      case 'die':
        Sfx.instance.play('hit');
        Timer(const Duration(milliseconds: 200), () => Sfx.instance.play('lose'));
        widget.state.recordDeath(
          eggs: data['eggs'] as int,
          passed: data['passed'] as int,
          levelId: widget.levelId,
          endless: _endless,
          daily: widget.daily,
        );
        _best = _bestValue();
        Timer(const Duration(milliseconds: 700), () {
          if (mounted) setState(() => _showDead = true);
        });
        break;
      case 'clear':
        _handleClear(data);
        break;
    }
  }

  int _bestValue() {
    final save = widget.state.save;
    if (_endless) return save.endlessBest;
    if (widget.daily) return save.dailyBest[SaveGame.todayKey()] ?? 0;
    if (widget.levelId != null) return save.best[widget.levelId!] ?? 0;
    return 0;
  }

  Future<void> _handleClear(Map<String, dynamic> data) async {
    final eggs = data['eggs'] as int;
    final total = data['totalEggs'] as int;
    if (widget.daily) {
      final reward = await widget.state.recordDailyClear(eggs: eggs, passed: data['passed'] as int);
      if (!mounted) return;
      setState(() {
        _stars = 3;
        _bonus = reward;
        _showClear = true;
      });
    } else {
      final stars = await widget.state.recordClear(levelId: widget.levelId!, eggs: eggs, totalEggs: total);
      if (!mounted) return;
      setState(() {
        _stars = stars;
        _bonus = 5 + stars * 3;
        _showClear = true;
      });
    }
    Sfx.instance.play('win');
  }

  void _tap() {
    if (_showHint) setState(() => _showHint = false);
    if (_paused || _showDead || _showClear) return;
    game.flap();
  }

  void _hideHintLater() {
    Timer(const Duration(milliseconds: 2600), () {
      if (mounted && _showHint) setState(() => _showHint = false);
    });
  }

  void _restart() {
    setState(() {
      _showDead = false;
      _showClear = false;
      _showHint = true;
      _paused = false;
      game.reset();
    });
    game.beginNow();
    _hideHintLater();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        game.resize(size.width, size.height);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _tap(),
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: GamePainter(game))),
              _hud(size),
              if (_showHint) _tapHint(),
              if (_showDead) _deadOverlay(),
              if (_showClear) _clearOverlay(),
              if (_paused) _pauseOverlay(),
              if (_fpsOn)
                Positioned(
                  right: 12,
                  bottom: 74,
                  child: const FpsOverlay(),
                ),
            ],
          ),
        );
      }),
    );
  }

  Widget _hud(Size size) {
    final progress = _endless ? 0.0 : (game.passed / widget.level.pipes).clamp(0.0, 1.0);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _HudButton(icon: Icons.pause_rounded, onTap: () => setState(() => _paused = true)),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 10,
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(999)),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progress,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFFDE047), Color(0xFFF59E0B)]),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const EggIcon(size: 14),
                      const SizedBox(width: 6),
                      Text('${game.eggs}', style: const TextStyle(fontFamily: 'Fredoka', fontSize: 14, color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                _endless ? '${game.passed}' : '${game.passed} / ${widget.level.pipes}',
                style: const TextStyle(
                  fontFamily: 'Fredoka',
                  fontSize: 22,
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2))],
                ),
              ),
            ),
            const Spacer(),
            Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Opacity(
                  opacity: 0.72,
                  child: Text(
                    kLookersHubName.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 9,
                      letterSpacing: 2.2,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      shadows: [Shadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 1))],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The quiet studio line on the result cards - the screen a player sees
  /// after every single run.
  Widget _brandLine() {
    return GestureDetector(
      onTap: () => launchUrl(Uri.parse(kLookersHubUrl), mode: LaunchMode.externalApplication),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF334155)]),
            ),
            child: const Center(
              child: Text('LH', style: TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            kLookersHubLabel,
            style: const TextStyle(fontSize: 11, letterSpacing: 0.4, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _overlayCard(List<Widget> children) {
    return Container(
      alignment: Alignment.center,
      color: const Color(0x8C031426),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.all(22),
        constraints: const BoxConstraints(maxWidth: 340),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 30, offset: const Offset(0, 14))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }

  Widget _tapHint() {
    final text = widget.state.save.seenTutorial
        ? 'TAP TO FLAP'
        : 'TAP TO FLAP  -  SLIP THROUGH THE GAPS';
    return Positioned(
      top: 118,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: _showHint ? 1 : 0,
          duration: const Duration(milliseconds: 450),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.26),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.touch_app_rounded, size: 15, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    text,
                    style: const TextStyle(
                      fontFamily: 'Fredoka',
                      fontSize: 11,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _deadOverlay() {
    return _overlayCard([
      const Text('CRASHED', style: TextStyle(fontFamily: 'Fredoka', fontSize: 30, color: Color(0xFFDC2626))),
      const SizedBox(height: 12),
      _resultRow('Pipes', '${game.passed}'),
      const SizedBox(height: 8),
      _resultRow('Eggs', '${game.eggs}'),
      const SizedBox(height: 8),
      _resultRow('Best here', '$_best'),
      const SizedBox(height: 12),
      _brandLine(),
      const SizedBox(height: 12),
      GameButton(label: 'RETRY', onTap: _restart),
      const SizedBox(height: 6),
      GameButton(
        label: 'BACK TO MAP',
        height: 46,
        fontSize: 14,
        color: Colors.white,
        textColor: const Color(0xFF0369A1),
        onTap: () => Navigator.of(context).pop(),
      ),
    ]);
  }

  Widget _clearOverlay() {
    return _overlayCard([
      const Text('LEVEL CLEAR', style: TextStyle(fontFamily: 'Fredoka', fontSize: 28, color: Color(0xFF16A34A))),
      const SizedBox(height: 10),
      StarRow(stars: _stars, size: 38),
      const SizedBox(height: 12),
      _resultRow('Eggs earned', '${game.eggs}'),
      const SizedBox(height: 8),
      _resultRow(widget.daily ? 'Daily bonus' : 'Bonus', '+$_bonus'),
      const SizedBox(height: 12),
      _brandLine(),
      const SizedBox(height: 12),
      if (widget.levelId != null && widget.levelId! < LevelConfig.totalLevels)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: GameButton(
            label: 'NEXT LEVEL',
            onTap: () {
              Navigator.of(context).pushReplacement(MaterialPageRoute(
                builder: (_) => GameScreen(
                  state: widget.state,
                  level: LevelConfig.forLevel(widget.levelId! + 1),
                  levelId: widget.levelId! + 1,
                ),
              ));
            },
          ),
        ),
      GameButton(
        label: 'BACK TO MAP',
        height: 46,
        fontSize: 14,
        color: Colors.white,
        textColor: const Color(0xFF0369A1),
        onTap: () => Navigator.of(context).pop(),
      ),
    ]);
  }

  Widget _pauseOverlay() {
    return _overlayCard([
      const Text('PAUSED', style: TextStyle(fontFamily: 'Fredoka', fontSize: 28, color: kInk)),
      const SizedBox(height: 16),
      GameButton(label: 'RESUME', onTap: () => setState(() => _paused = false)),
      const SizedBox(height: 6),
      GameButton(
        label: _fpsOn ? 'FPS COUNTER: ON' : 'FPS COUNTER: OFF',
        height: 46,
        fontSize: 14,
        color: _fpsOn ? const Color(0xFFFDE047) : Colors.white,
        textColor: kInk,
        onTap: () => setState(() => _fpsOn = !_fpsOn),
      ),
      const SizedBox(height: 6),
      GameButton(
        label: 'QUIT',
        height: 46,
        fontSize: 14,
        color: Colors.white,
        textColor: const Color(0xFF0369A1),
        onTap: () => Navigator.of(context).pop(),
      ),
    ]);
  }

  Widget _resultRow(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF475569))),
          Text(value, style: const TextStyle(fontFamily: 'Fredoka', fontSize: 18, color: kInk)),
        ],
      ),
    );
  }
}

class _HudButton extends StatelessWidget {
  const _HudButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }
}
