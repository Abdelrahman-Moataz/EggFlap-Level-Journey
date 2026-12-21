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
import '../perf.dart';
import '../save_game.dart';
import '../widgets/fps_overlay.dart';
import '../widgets/kaser_end.dart';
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
  // ?fps=1 turns the frame-time readout on. Without it this is one string
  // comparison when the screen is built and nothing else.
  bool _fpsOn = Uri.base.queryParameters['fps'] == '1';

  /// ?opt=0 restores the old behaviour, where every tick rebuilt the whole
  /// screen. With it on, the tick drives the engine and the painter and no
  /// widget at all unless a number the HUD shows actually changed.
  final bool _opt = Uri.base.queryParameters['opt'] != '0';
  final ValueNotifier<int> _frameN = ValueNotifier<int>(0);
  final ValueNotifier<int> _eggsN = ValueNotifier<int>(0);
  final ValueNotifier<int> _passedN = ValueNotifier<int>(0);
  final ValueNotifier<int> _shieldsN = ValueNotifier<int>(0);
  final ValueNotifier<double> _progressN = ValueNotifier<double>(0);
  bool _showDead = false;
  bool _showClear = false;
  bool _showReady = !const bool.fromEnvironment('EGG_AUTO_CLEAR');
  int _stars = 0;
  int _bonus = 0;
  int _best = 0;
  bool _record = false;
  /// The day's best before this run, so beating it can be said once.
  int _dayBestBefore = 0;
  bool _recordSaid = false;
  /// The day's 25-egg target was met in this run, and said once.
  bool _dayDone = false;

  bool get _endless => widget.levelId == null && !widget.daily;

  @override
  void initState() {
    super.initState();
    // Nasour flies his own mode; the picker applies everywhere else.
    final character = widget.level.kaser ? kNasour : characterById(widget.state.flyingBird);
    game = EggGame(
      level: widget.level,
      character: character,
      perk: Perk.forKey(character.perkKey),
      endless: _endless,
      seed: widget.daily ? dailySeedFor(SaveGame.todayKey()) : null,
    );
    game.onEvent = _onEvent;
    if (widget.level.kaser) {
      _dayBestBefore = widget.state.save.kaserBest[SaveGame.todayKey()] ?? 0;
    }
    if (const bool.fromEnvironment('EGG_AUTO_CLEAR')) {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) game.flap();
      });
      Future.delayed(
          const Duration(
              milliseconds: int.fromEnvironment('EGG_AUTO_CLEAR_MS', defaultValue: 2700)), () {
        if (mounted) game.debugClear();
      });
    }
    _ticker = createTicker(_tick)..start();
    if (Perf.prof >= 2) SchedulerBinding.instance.addTimingsCallback(_onTimings);
    Sfx.instance.init();
  }

  /// What the framework itself reports for each frame: how long it spent
  /// building widgets and how long the raster thread took. The step and paint
  /// stopwatches only see this app's own work; these two see the rest of the
  /// frame, so a gap between them and the observed frame time is time spent
  /// outside the framework.
  void _onTimings(List<FrameTiming> timings) {
    if (timings.isEmpty) return;
    final t = timings.last;
    Perf.buildMs = t.buildDuration.inMicroseconds / 1000.0;
    Perf.rasterMs = t.rasterDuration.inMicroseconds / 1000.0;
  }

  @override
  void dispose() {
    if (Perf.prof >= 2) SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _frameN.dispose();
    _eggsN.dispose();
    _passedN.dispose();
    _shieldsN.dispose();
    _progressN.dispose();
    _ticker.dispose();
    super.dispose();
  }

  /// The simulation runs in fixed steps of at most this long. A frame that
  /// takes 200 ms is twelve of these, not one long jump, so the bird can never
  /// move from one side of a pipe to the other inside a single collision test.
  static const double _maxStep = 1 / 120;

  void _tick(Duration elapsed) {
    final frame = (elapsed - _last).inMicroseconds / 1000000.0;
    _last = elapsed;
    if (_paused) return;
    // A backgrounded tab can hand back a huge elapsed time; the cap keeps a
    // return from the app switcher from fast-forwarding the whole run.
    final budget = frame.clamp(0.0, 0.25);
    final steps = (budget / _maxStep).ceil().clamp(1, 30);
    final dt = budget / steps;
    final sw = Perf.prof > 0 ? (Stopwatch()..start()) : null;
    for (var i = 0; i < steps; i++) {
      game.update(dt);
    }
    if (sw != null) Perf.stepMs = sw.elapsedMicroseconds / 1000.0;
    if (_opt) {
      // ValueNotifier only notifies when the value actually changes, so a
      // frame with no score change rebuilds nothing and lays out no text.
      _frameN.value = _frameN.value + 1;
      _eggsN.value = game.eggs;
      _passedN.value = game.passed;
      _shieldsN.value = game.shields;
      _progressN.value =
          _endless ? 0.0 : (game.passed / widget.level.pipes).clamp(0.0, 1.0);
    } else {
      setState(() {});
    }
  }

  /// The mode's voice. One line at a time: nothing within 2.5 s of the last
  /// one, and nothing in the first 1.5 s of the run except the start line.
  DateTime? _lastVoice;
  DateTime? _lastBrakeLine;
  void _say(String name) {
    if (!widget.level.kaser) return;
    if (game.time < 1.5) return;
    final now = DateTime.now();
    final last = _lastVoice;
    if (last != null && now.difference(last).inMilliseconds < 2500) return;
    _lastVoice = now;
    Sfx.instance.playTakes(name);
  }

  void _onEvent(String type, Map<String, dynamic> data) {
    switch (type) {
      case 'flap':
        Sfx.instance.play('flap');
        break;
      case 'start':
        if (widget.level.kaser) {
          _lastVoice = DateTime.now();
          Sfx.instance.playTakes('kaser_01_start');
        }
        setState(() => _showReady = false);
        if (!widget.state.save.seenTutorial) {
          widget.state.save.seenTutorial = true;
          widget.state.save.save();
        }
        break;
      case 'point':
        final passed = data['passed'] as int? ?? 0;
        // In the mode a cleared pipe is never silent: three short tones take
        // turns, so the sound of getting through changes as the run goes on.
        Sfx.instance.playCycle(widget.level.kaser ? 'clear' : 'point');
        if (passed == 1) _say('kaser_02_first_pipe');
        // Only a real previous best can be beaten; the first run of a day has none.
        if (!_recordSaid && _dayBestBefore > 0 && passed > _dayBestBefore) {
          _recordSaid = true;
          _say('kaser_12_record');
        }
        if (passed == 10) _say('kaser_03_ten');
        if (passed > 10 && passed % 20 == 0) _say('kaser_04_twenty');
        break;
      case 'kaser_near':
        _say('kaser_09_near');
        break;
      case 'kaser_burst':
        _say('kaser_05_burst');
        break;
      case 'kaser_shield':
        // Gaining a shield gets its own ping, so having one is a sound he can
        // hear rather than a thing he has to remember.
        Sfx.instance.playCycle('shield_on');
        _say('kaser_07_shield');
        break;
      case 'kaser_saved':
        _say('kaser_08_saved');
        break;
      case 'shield_break':
        // The shield eating a hit has to sound like something breaking, not
        // like a flap, or the save reads as a hit that did nothing.
        Sfx.instance.playCycle('shield_break');
        break;
      case 'kaser_fast':
        _say('kaser_10_fast');
        break;
      case 'kaser_brake':
        // An egg can come every couple of seconds, and a line on every one is
        // the kind of thing that grates. The coin tone already marks the egg;
        // the line speaks once every few.
        if (DateTime.now().difference(_lastBrakeLine ?? DateTime.fromMillisecondsSinceEpoch(0)).inMilliseconds > 6000) {
          _lastBrakeLine = DateTime.now();
          _say('kaser_06_egg');
        }
        break;
      case 'egg':
        // Three coin tones take turns, so a chain of eggs does not machine-gun
        // one note.
        Sfx.instance.playCycle('egg');
        if (widget.level.kaser && !_dayDone && game.eggs >= kKaserDailyTarget) {
          _dayDone = true;
          _say('kaser_14_daily_done');
          widget.state.markKaserDone();
        }
        break;
      case 'die':
        if (widget.level.kaser) _say('kaser_11_crash');
        Sfx.instance.playCycle('hit');
        Timer(const Duration(milliseconds: 200), () => Sfx.instance.playCycle('lose'));
        final prevBest = _bestValue();
        widget.state.recordDeath(
          eggs: data['eggs'] as int,
          passed: data['passed'] as int,
          levelId: widget.levelId,
          endless: _endless,
          daily: widget.daily,
          kaser: widget.level.kaser,
        );
        _record = game.passed > prevBest;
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
    if (widget.level.kaser) return save.kaserBest[SaveGame.todayKey()] ?? 0;
    if (_endless) return save.endlessBest;
    if (widget.daily) return save.dailyBest[SaveGame.todayKey()] ?? 0;
    if (widget.levelId != null) return save.best[widget.levelId!] ?? 0;
    return 0;
  }

  Future<void> _handleClear(Map<String, dynamic> data) async {
    final eggs = data['eggs'] as int;
    final total = data['totalEggs'] as int;
    // Let the finish celebration play out before the card covers it. The last
    // level gets longer: its ending is the payoff, not a tick.
    final last = widget.levelId != null &&
        (widget.levelId! >= LevelConfig.totalLevels || widget.levelId == 200);
    await Future<void>.delayed(Duration(milliseconds: last ? 2600 : 1650));
    if (!mounted) return;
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
    Sfx.instance.playCycle('win');
  }

  void _tap() {
    if (_paused || _showDead || _showClear) return;
    game.flap();
  }

  /// A press spends a free skip if he is holding one, otherwise the egg price.
  /// The button shows which of the two it will be before it is pressed.
  void _skip() {
    if (!game.canSkipNow) return;
    if (widget.state.save.freeSkips > 0) {
      widget.state.useFreeSkip();
    } else if (widget.state.save.eggs >= kSkipEggCost) {
      widget.state.spendEggs(kSkipEggCost);
    } else {
      game.popText('NEED $kSkipEggCost EGGS');
      return;
    }
    Sfx.instance.playCycle('click');
    setState(() => game.skipNextPipe());
  }

  void _restart() {
    setState(() {
      _showDead = false;
      _showClear = false;
      _showReady = true;
      _paused = false;
      game.reset();
    });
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
              Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: GamePainter(game, repaint: _opt ? _frameN : null))),
              ),
              // The HUD changes only when the score does: keep it out of the
              // layer that repaints every frame.
              RepaintBoundary(child: _hud(size)),
              // The pipe skip sits at the bottom of the screen, over the ground
              // strip, where a thumb already is. At the top it was out of sight
              // and out of reach while the other thumb is flapping.
              if (Perf.hud)
                Positioned(
                  right: 12,
                  bottom: 12 + MediaQuery.of(context).padding.bottom,
                  child: _SkipButton(
                    free: widget.state.save.freeSkips,
                    eggs: widget.state.save.eggs,
                    enabled: game.canSkipNow,
                    onTap: _skip,
                  ),
                ),
              if (_showReady) _readyOverlay(),
              if (_showDead)
                widget.level.kaser
                    ? KaserEndScreen(
                        passed: game.passed,
                        eggs: game.eggs,
                        best: _best,
                        cleared: game.passed >= widget.level.pipes,
                        isRecord: _record,
                        dayDone: _dayDone || widget.state.save.kaserDone == SaveGame.todayKey(),
                        onRetry: _restart,
                        onBack: () => Navigator.of(context).pop(),
                      )
                    : _deadOverlay(),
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
    if (!Perf.hud) return const SizedBox.shrink();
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
                  child: ValueListenableBuilder<double>(
                    valueListenable: _progressN,
                    builder: (context, progress, _) => Container(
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
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<int>(
                  valueListenable: _shieldsN,
                  builder: (context, shields, _) => shields <= 0
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF7DD3FC).withValues(alpha: 0.30),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF7DD3FC).withValues(alpha: 0.75), width: 1.2),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.shield_rounded, size: 14, color: Color(0xFFE0F2FE)),
                                const SizedBox(width: 4),
                                Text('$shields', style: const TextStyle(fontFamily: 'Fredoka', fontSize: 14, color: Colors.white)),
                              ],
                            ),
                          ),
                        ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const EggIcon(size: 14),
                      const SizedBox(width: 6),
                      ValueListenableBuilder<int>(
                        valueListenable: _eggsN,
                        builder: (context, eggs, _) => Text('$eggs', style: const TextStyle(fontFamily: 'Fredoka', fontSize: 14, color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: ValueListenableBuilder<int>(
                valueListenable: _passedN,
                builder: (context, passed, _) => Text(
                  _endless ? '$passed' : '$passed / ${widget.level.pipes}',
                  style: const TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 22,
                    color: Colors.white,
                    shadows: [Shadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2))],
                  ),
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

  Widget _readyOverlay() {
    if (widget.level.kaser) {
      return _overlayCard([
        const Text('DAILY KASER HWA',
            style: TextStyle(fontSize: 10, letterSpacing: 2.5, fontWeight: FontWeight.w700, color: kSkyBottom)),
        const SizedBox(height: 6),
        const Text('Nasour', style: TextStyle(fontFamily: 'Fredoka', fontSize: 28, color: kInk)),
        const SizedBox(height: 8),
        Text(
          widget.state.save.seenTutorial
              ? 'Tap anywhere to fly.'
              : 'Tap anywhere to fly. Every egg is a brake, every third one is a shield.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
        ),
        const SizedBox(height: 14),
        const Icon(Icons.touch_app_rounded, size: 34, color: kSkyBottom),
      ]);
    }
    final isDaily = widget.daily;
    final title = _endless
        ? 'How far can you fly?'
        : isDaily
            ? "Today's run"
            : widget.level.theme.name;
    final kicker = _endless
        ? 'ENDLESS MODE'
        : isDaily
            ? 'DAILY CHALLENGE · ${widget.level.pipes} PIPES'
            : widget.level.id >= LevelConfig.totalLevels
                ? 'THE EGGSTAR · FINAL LEVEL · ${widget.level.pipes} PIPES'
                : 'LEVEL ${widget.level.id} · ${widget.level.label} · ${widget.level.pipes} PIPES';
    return _overlayCard([
      Text(kicker, style: const TextStyle(fontSize: 10, letterSpacing: 2.5, fontWeight: FontWeight.w700, color: kSkyBottom)),
      const SizedBox(height: 6),
      Text(title, style: const TextStyle(fontFamily: 'Fredoka', fontSize: 28, color: kInk)),
      const SizedBox(height: 8),
      Text(
        widget.state.save.seenTutorial
            ? 'Tap anywhere to fly.'
            : 'Tap anywhere to fly. Slip through the gaps and grab the eggs.',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
      ),
      if (widget.level.idea.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(
          widget.level.idea,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: kSkyBottom.withValues(alpha: 0.9)),
        ),
      ],
      const SizedBox(height: 14),
      const Icon(Icons.touch_app_rounded, size: 34, color: kSkyBottom),
    ]);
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

  /// Level 200 was the end of the tour until it grew a second half. Clearing
  /// it now says what he did and opens the next two hundred, rather than
  /// reading as "you have not finished" to somebody who did finish.
  bool get _isCrown => widget.levelId == 200 && LevelConfig.totalLevels > 200;

  Widget _clearOverlay() {
    if (widget.levelId != null && widget.levelId! >= LevelConfig.totalLevels) {
      return _finaleOverlay();
    }
    if (_isCrown) return _crownOverlay();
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

  /// The end of the tour. Not a level-clear card: the run's own totals, and a
  /// single way back to the map.
  Widget _crownOverlay() {
    final save = widget.state.save;
    final stars = save.stars.values.fold<int>(0, (a, b) => a + b);
    return _overlayCard([
      const Text('THE EGGSTAR CROWN',
          style: TextStyle(fontFamily: 'Fredoka', fontSize: 26, color: Color(0xFFF59E0B))),
      const SizedBox(height: 6),
      const Text('Two hundred levels, and the crown is yours',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Quicksand', fontSize: 13, color: Color(0xFF475569))),
      const SizedBox(height: 14),
      _resultRow('Stars', '$stars'),
      const SizedBox(height: 8),
      _resultRow('Eggs', '${save.eggs}'),
      const SizedBox(height: 14),
      const Text('THE TOUR CONTINUES',
          style: TextStyle(fontFamily: 'Fredoka', fontSize: 15, letterSpacing: 1.5, color: Color(0xFF0369A1))),
      const SizedBox(height: 4),
      const Text('Two hundred more, through places nobody has flown',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Quicksand', fontSize: 12, color: Color(0xFF475569))),
      const SizedBox(height: 14),
      GameButton(
        label: 'KEEP CLIMBING',
        height: 48,
        fontSize: 15,
        onTap: () {
          Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => GameScreen(
              state: widget.state,
              level: LevelConfig.forLevel(201),
              levelId: 201,
            ),
          ));
        },
      ),
      const SizedBox(height: 6),
      GameButton(
        label: 'BACK TO MAP',
        height: 42,
        fontSize: 13,
        color: Colors.white,
        textColor: const Color(0xFF0369A1),
        onTap: () => Navigator.of(context).pop(),
      ),
    ]);
  }

  Widget _finaleOverlay() {
    final save = widget.state.save;
    final stars = save.stars.values.fold<int>(0, (a, b) => a + b);
    return _overlayCard([
      const Text('THE EGGSTAR',
          style: TextStyle(fontFamily: 'Fredoka', fontSize: 30, color: Color(0xFFF59E0B))),
      const SizedBox(height: 6),
      const Text('You climbed all 130 levels',
          style: TextStyle(fontFamily: 'Quicksand', fontSize: 13, color: Color(0xFF475569))),
      const SizedBox(height: 14),
      _resultRow('Stars', '$stars'),
      const SizedBox(height: 8),
      _resultRow('Eggs', '${save.eggs}'),
      const SizedBox(height: 12),
      _brandLine(),
      const SizedBox(height: 12),
      GameButton(
        label: 'WATCH AGAIN',
        height: 42,
        fontSize: 13,
        color: const Color(0xFFFFF7E0),
        textColor: const Color(0xFF92400E),
        onTap: _watchEndingAgain,
      ),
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

  /// Plays the ending once more without making him fly the level again.
  void _watchEndingAgain() {
    setState(() => _showClear = false);
    game.replayFinale();
    Future<void>.delayed(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _showClear = true);
    });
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

/// The pipe skip, in the bottom right corner. It is named on the button and
/// carries a light outline, because it has to be found by someone who has never
/// pressed it: it shows how many free skips are in hand and switches to the egg
/// price once they run out, so the cost is visible before the press.
class _SkipButton extends StatelessWidget {
  const _SkipButton({
    required this.free,
    required this.eggs,
    required this.onTap,
    required this.enabled,
  });

  final int free;
  final int eggs;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final freeLeft = free > 0;
    final live = enabled && (freeLeft || eggs >= kSkipEggCost);
    final ink = live ? Colors.white : Colors.white24;
    return GestureDetector(
      onTap: live ? onTap : null,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: live ? 0.62 : 0.34),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: live ? 0.55 : 0.20), width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PipeSkipIcon(color: ink, size: 22),
            const SizedBox(width: 5),
            Text(
              'SKIP',
              style: TextStyle(
                fontFamily: 'Fredoka',
                fontSize: 13,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
            const SizedBox(width: 8),
            if (freeLeft)
              Text('x$free', style: TextStyle(fontFamily: 'Fredoka', fontSize: 12, color: ink))
            else ...[
              Opacity(opacity: live ? 1 : 0.4, child: const EggIcon(size: 11)),
              const SizedBox(width: 2),
              Text('$kSkipEggCost', style: TextStyle(fontFamily: 'Fredoka', fontSize: 12, color: ink)),
            ],
          ],
        ),
      ),
    );
  }
}

/// The skip's own icon: a pipe with a gap in it and an arrow going through the
/// gap. A plain chevron said "next"; this says what the button does.
class _PipeSkipIcon extends StatelessWidget {
  const _PipeSkipIcon({required this.color, this.size = 22});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _PipeSkipPainter(color)),
      );
}

class _PipeSkipPainter extends CustomPainter {
  _PipeSkipPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()..color = color;
    final stubW = w * 0.30;
    final stubH = h * 0.30;
    // The pipe, cut in two: the gap is the thing the button gets you through.
    canvas.drawRect(Rect.fromLTWH(0, 0, stubW, stubH), fill);
    canvas.drawRect(Rect.fromLTWH(0, h - stubH, stubW, stubH), fill);
    // The bird's path, straight through that gap.
    final stroke = Paint()
      ..color = color
      ..strokeWidth = h * 0.12
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final y = h * 0.5;
    canvas.drawLine(Offset(w * 0.30, y), Offset(w * 0.72, y), stroke);
    final head = Path()
      ..moveTo(w * 0.60, h * 0.26)
      ..lineTo(w * 0.88, y)
      ..lineTo(w * 0.60, h * 0.74);
    canvas.drawPath(head, stroke);
  }

  @override
  bool shouldRepaint(_PipeSkipPainter old) => old.color != color;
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
