import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app_state.dart';
import '../brand.dart';
import '../game/sprites.dart';
import '../models.dart';
import '../audio.dart';
import '../widgets/ui.dart';

/// Boss levels: every 30 levels the bird meets that chapter's monster.
///
/// The eggs are ammunition here, but never his bank: each boss carries its own
/// fixed shot count, and a retry refills it. Beating the boss opens the next
/// level; running out of shots costs nothing but the walk back to the door.
class BossScreen extends StatefulWidget {
  const BossScreen({super.key, required this.state, required this.levelId});

  final AppState state;
  final int levelId;

  /// A boss sits on every level that is a multiple of thirty, and on the last
  /// level when the final-boss flag is on.
  static bool isBossLevel(int id) =>
      id % 30 == 0 || (kBossOnFinalLevel && id == LevelConfig.totalLevels);

  /// 1 for the first boss at level 30, and on up: 13 at the boss on 390.
  static int indexFor(int levelId) => levelId ~/ 30;

  /// Where this boss sits on the skip ladder: 0 for the first boss, 12 for the
  /// boss on 390, and the finale at the top of the ladder.
  static int skipIndexFor(int levelId) =>
      (kBossOnFinalLevel && levelId == LevelConfig.totalLevels)
          ? indexFor(LevelConfig.totalLevels)
          : indexFor(levelId) - 1;

  /// Shots in the pool: 20 at the first boss, rising by two each time.
  static int shotsFor(int levelId) => 20 + 2 * indexFor(levelId);

  /// Hits the monster takes: fewer than the pool, so a steady aim wins and
  /// the gap closes a little with every boss.
  static int hitsFor(int levelId) => 9 + 2 * indexFor(levelId);

  /// The boss is a big hostile bird, built from the bird art that already
  /// ships with the game: one existing sprite, scaled up and tinted with the
  /// chapter's colour, facing the player.
  static const List<String> _bossSprites = [
    'bird_9', // Grumpy
    'bird_10', // Blue Bat
    'bird_11', // Dragon
    'bird_13', // Icy
    'bird_15', // Sultan
  ];

  static String spriteFor(int levelId) {
    if (kBossOnFinalLevel && levelId == LevelConfig.totalLevels) return 'boss_spike';
    final i = indexFor(levelId) - 1;
    // Every boss is its own creature, and no creature shares art with a bird
    // the aviary sells - Fluffy is the one exception, and it is a monster now.
    const creatures = {
      0: 'boss_imp',
      1: 'boss_shroom',
      2: 'boss_jelly',
      3: 'boss_skull',
      4: 'boss_cube',
      5: 'boss_fluffy',
      6: 'boss_blob',
      7: 'boss_dark',
      8: 'boss_cyclops',
      9: 'boss_bug',
      10: 'boss_worm',
      11: 'boss_spider',
      12: 'boss_box',
    };
    final creature = creatures[i];
    if (creature != null) return creature;
    // The rest cycle the six faces, so no two bosses in a row wear the same
    // bird, and the chapter's tint carries the difference.
    return _bossSprites[i % _bossSprites.length];
  }

  /// The name of the creature in this level's ring, whether it is a bird the
  /// aviary knows or one of the three that only exist as a boss.
  static String spriteNameFor(int levelId) {
    final id = spriteFor(levelId);
    for (final c in kCharacters) {
      if (c.id == id) return c.name;
    }
    // What the thing actually is, for the line under its title: the title is
    // the name he fights, this is the creature wearing it.
    const creatures = {
      'boss_worm': 'Burrow Worm',
      'boss_spider': 'Silk Spider',
      'boss_box': 'Teal Box',
      'boss_skull': 'Skull',
      'boss_blob': 'Bubble Blob',
      'boss_bug': 'Carapace Bug',
      'boss_fluffy': 'Fluffy Bat',
      'boss_imp': 'Horned Imp',
      'boss_shroom': 'Spore Cap',
      'boss_jelly': 'Violet Jelly',
      'boss_cube': 'Cube Monster',
      'boss_dark': 'Shade',
      'boss_cyclops': 'Red Cyclops',
      'boss_spike': 'Spiked Shell',
    };
    return creatures[id] ?? id;
  }

  static String nameFor(int levelId) {
    const names = [
      'The First Flame',
      'The Spore Crown',
      'The Violet Drift',
      'The Bone Lantern',
      'The Cold Foundry',
      'The Velvet Shriek',
      'The Glutton',
      'The Hungry Dark',
      'The Red Sentinel',
      'The Chitin Lord',
      'The Burrow King',
      'The Silk Widow',
      'The Teal Warden',
    ];
    if (kBossOnFinalLevel && levelId == LevelConfig.totalLevels) {
      return 'The Last Shell';
    }
    final i = indexFor(levelId) - 1;
    return (i >= 0 && i < names.length) ? names[i] : 'The Teal Warden';
  }

  @override
  State<BossScreen> createState() => _BossScreenState();
}

class _BossScreenState extends State<BossScreen> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  final math.Random _rand = math.Random();

  double _birdY = 0.5; // 0 top, 1 bottom
  double _birdV = 0;
  double _monsterY = 0.5;
  double _monsterX = 0.80;
  double _monsterT = 0;
  double _lunge = 0;
  double _phase = 0;
  double _boltT = 0;

  final List<Offset> _eggs = []; // x in 0..1, y in 0..1
  final List<Offset> _bolts = [];

  late int _ammo = BossScreen.shotsFor(widget.levelId);
  late int _hp = BossScreen.hitsFor(widget.levelId);
  late final int _hpMax = BossScreen.hitsFor(widget.levelId);
  late final int _shotsMax = BossScreen.shotsFor(widget.levelId);

  bool _won = false;
  bool _lost = false;
  /// Set once the pass is paid here, so the screen can show the new balance and
  /// never charge a second time.
  bool _passed = false;
  bool _saved = false;
  /// True once he has lost this boss, now or on an earlier visit. The skip is
  /// only ever offered after a real loss.
  late bool _lostBefore = widget.state.bossLost(widget.levelId);
  bool get _alreadyPassed =>
      _passed || widget.state.save.bossesPassed.contains(widget.levelId);
  int _earned = 0;

  int get _index => BossScreen.indexFor(widget.levelId);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _flap() {
    if (_won || _lost) return;
    _birdV = -0.85;
  }

  void _fire() {
    if (_won || _lost || _ammo <= 0) return;
    Sfx.instance.playCycle('click');
    setState(() {
      _ammo -= 1;
      _eggs.add(Offset(0.16, _birdY));
    });
  }

  void _restart() {
    setState(() {
      _ammo = _shotsMax;
      _hp = _hpMax;
      _eggs.clear();
      _bolts.clear();
      _birdY = 0.5;
      _birdV = 0;
      _monsterY = 0.5;
      _won = false;
      _lost = false;
      _saved = false;
    });
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero
        ? 1 / 60
        : (elapsed - _last).inMicroseconds / 1000000.0;
    _last = elapsed;
    if (dt <= 0 || _won || _lost) return;
    final step = dt.clamp(0.0, 1 / 20);

    setState(() {
      _phase += step * 2.4;

      // Bird: gravity, flapped back up by taps.
      _birdV += 2.2 * step;
      _birdY += _birdV * step;
      if (_birdY < 0.06) {
        _birdY = 0.06;
        _birdV = 0;
      }
      if (_birdY > 0.94) {
        _birdY = 0.94;
        _birdV = 0;
      }

      // The boss flies: a fast beat, a slow sweep across its side of the
      // screen and a lunge now and then, so it is never a drifting target.
      _monsterT += step;
      final speed = 0.9 + 0.12 * _index;
      _monsterY = 0.5 +
          0.20 * math.sin(_monsterT * speed) +
          0.07 * math.sin(_monsterT * speed * 2.7 + 1.1);
      _monsterX = 0.80 -
          0.06 * math.sin(_monsterT * (0.6 + 0.05 * _index)) -
          (_lunge > 0 ? 0.10 * math.sin((1 - _lunge) * math.pi) : 0);
      if (_lunge > 0) {
        _lunge = math.max(0, _lunge - step * 2.2);
      } else if (_rand.nextDouble() < step * 0.35) {
        _lunge = 1;
      }

      // Monster lobs a slow bolt at the bird.
      _boltT += step;
      final gap = math.max(0.65, 1.25 - 0.08 * _index);
      if (_boltT > gap) {
        _boltT = 0;
        _bolts.add(Offset(_monsterX + 0.02, _monsterY));
      }

      // Eggs fly right and hit if they meet the monster's body.
      for (final e in List<Offset>.from(_eggs)) {
        final n = Offset(e.dx + 1.5 * step, e.dy);
        if ((n.dx - _monsterX).abs() < 0.12 && (n.dy - _monsterY).abs() < 0.13) {
          _eggs.remove(e);
          _hp = math.max(0, _hp - 1);
          Sfx.instance.playCycle('egg');
          continue;
        }
        if (n.dx > 1.05) {
          _eggs.remove(e);
        } else {
          _eggs[_eggs.indexOf(e)] = n;
        }
      }

      // Bolts fly left; a hit costs a shot and shoves the bird back.
      for (final b in List<Offset>.from(_bolts)) {
        final n = Offset(b.dx - 0.75 * step, b.dy);
        if ((n.dx - 0.16).abs() < 0.09 && (n.dy - _birdY).abs() < 0.09) {
          _bolts.remove(b);
          _ammo = math.max(0, _ammo - 1);
          _birdV = 0.5;
          continue;
        }
        if (n.dx < -0.05) {
          _bolts.remove(b);
        } else {
          _bolts[_bolts.indexOf(b)] = n;
        }
      }

      if (_hp <= 0) {
        _won = true;
        _earned = 25 + 5 * _index;
      } else if (_ammo <= 0 && _eggs.isEmpty) {
        if (!_lost) {
          _lost = true;
          _lostBefore = true;
          widget.state.recordBossLoss(widget.levelId);
        }
      }
    });

    if (_won && !_saved) {
      _saved = true;
      widget.state.recordBossWin(levelId: widget.levelId, eggs: _earned);
    }
  }

  /// The pass: a flat price, paid once, that opens the next level without
  /// counting as a win. It sits under the fight on every boss level, disabled
  /// with the reason written on it when he cannot afford it yet.
  Widget _passBar() {
    final eggs = widget.state.save.eggs;
    final passed = _alreadyPassed;
    final short = kBossPassCost - eggs;
    final can = !passed && short <= 0;
    final label = passed
        ? 'Passed · the monster still stands'
        : 'PASS · $kBossPassCost eggs';
    final note = passed
        ? 'Level ${widget.levelId + 1} is open. Beat it for real to light its row.'
        : can
            ? 'You have $eggs. Opens level ${widget.levelId + 1}; the monster stays unbeaten.'
            : eggs == 0
                ? 'You have no eggs yet. A pass costs $kBossPassCost.'
                : 'You have $eggs eggs, $short short of the $kBossPassCost it costs.';
    return Opacity(
      opacity: can ? 1 : 0.75,
      child: Container(
        decoration: BoxDecoration(
          color: can ? Colors.white.withValues(alpha: 0.10) : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: can ? const Color(0xFFF59E0B) : Colors.white.withValues(alpha: 0.22),
            width: can ? 1.6 : 1,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontFamily: 'Fredoka',
                          fontSize: 14,
                          color: can ? const Color(0xFFFDE68A) : Colors.white.withValues(alpha: 0.8))),
                  const SizedBox(height: 2),
                  Text(note,
                      style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white.withValues(alpha: 0.62))),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: can ? const Color(0xFFF59E0B) : Colors.white.withValues(alpha: 0.18),
                foregroundColor: can ? Colors.white : Colors.white.withValues(alpha: 0.6),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onPressed: can ? _doPass : null,
              child: Text(passed ? 'Passed' : 'Pass',
                  style: const TextStyle(fontFamily: 'Fredoka', fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1020),
      body: Stack(
          children: [
            Positioned.fill(
              // The arena stops above the pass strip, so the bird never sits
              // behind the button and every tap on the button is the button's.
              bottom: 104,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _flap,
                child: CustomPaint(
                painter: _BossPainter(
                  birdY: _birdY,
                  monsterY: _monsterY,
                  monsterX: _monsterX,
                  phase: _phase,
                  playerId: widget.state.flyingBird,
                  bossId: BossScreen.spriteFor(widget.levelId),
                  eggs: _eggs,
                  bolts: _bolts,
                  index: _index,
                  flash: _won,
                ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(BossScreen.nameFor(widget.levelId),
                                  style: const TextStyle(
                                      fontFamily: 'Fredoka',
                                      fontSize: 18,
                                      color: Colors.white)),
                              Text('level ${widget.levelId} · boss',
                                  style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.7),
                                      fontSize: 11)),
                            ],
                          ),
                        ),
                        _Pill(text: '$_ammo shots'),
                        const SizedBox(width: 6),
                        _Pill(text: '${widget.state.save.eggs} eggs'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _hp / _hpMax,
                        minHeight: 10,
                        backgroundColor: Colors.white.withValues(alpha: 0.15),
                        valueColor: const AlwaysStoppedAnimation(Color(0xFFF87171)),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                          onTap: _fire,
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFF59E0B),
                              boxShadow: [
                                BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4)),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.egg_alt_rounded,
                                    color: Colors.white, size: 30),
                                const SizedBox(height: 2),
                                Text('FIRE',
                                    style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.95),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12)),
                              ],
                            ),
                          ),
                        ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _passBar(),
                    const SizedBox(height: 6),
                    Text('tap to fly · fire at the monster',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6), fontSize: 11)),
                  ],
                ),
              ),
            ),
            if (_won || _lost)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.55),
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 28),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_won ? 'Boss beaten' : 'Out of shots',
                              style: const TextStyle(
                                  fontFamily: 'Fredoka',
                                  fontSize: 22,
                                  color: Color(0xFF1F2937))),
                          const SizedBox(height: 6),
                          Text(
                            _won
                                ? '+$_earned eggs · level ${widget.levelId + 1} is open'
                                : 'The pool refills for free. Try again.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: const Color(0xFF1F2937).withValues(alpha: 0.75),
                                fontSize: 12),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF0EA5E9)),
                              onPressed: () {
                                if (_won) {
                                  Navigator.of(context).pop();
                                } else {
                                  _restart();
                                }
                              },
                              child: Text(_won ? 'Continue' : 'Retry'),
                            ),
                          ),
                          if (!_won) ...[
                            const SizedBox(height: 12),
                            const Divider(height: 1),
                            const SizedBox(height: 10),
                            Text(
                              _alreadyPassed
                                  ? 'You passed this one for ${kBossPassCost} eggs. '
                                      'The next level is open and the monster is '
                                      'still unbeaten in the Monsters tab.'
                                  : '${_lostBefore ? 'Still stuck' : 'Stuck'}? Pass it for $kBossPassCost eggs. The next '
                                      'level opens, the monster stays unbeaten in the '
                                      'Monsters tab, and the eggs are not paid back.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: const Color(0xFF1F2937).withValues(alpha: 0.7),
                                  fontSize: 11),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFB45309),
                                  side: const BorderSide(color: Color(0xFFF59E0B), width: 1.6),
                                ),
                                onPressed: (!_alreadyPassed &&
                                        widget.state.save.eggs >= kBossPassCost)
                                    ? _doPass
                                    : null,
                                child: Text(
                                    _alreadyPassed
                                        ? 'Passed · the monster still stands'
                                        : 'Pass for $kBossPassCost eggs',
                                    style: const TextStyle(fontFamily: 'Fredoka', fontSize: 14)),
                              ),
                            ),
                            if (!_alreadyPassed && widget.state.save.eggs < kBossPassCost) ...[
                              const SizedBox(height: 6),
                              Text(
                                'You have ${widget.state.save.eggs} eggs. '
                                'A pass costs $kBossPassCost.',
                                style: TextStyle(
                                    color: const Color(0xFF1F2937).withValues(alpha: 0.6),
                                    fontSize: 10.5),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
    );
  }

  /// Charges the pass once, then shows the new balance on the screen it was
  /// paid on, so the eggs leaving the bank is visible, not just implied.
  Future<void> _doPass() async {
    final ok = await widget.state.passBoss(levelId: widget.levelId);
    if (!ok || !mounted) return;
    setState(() => _passed = true);
    Sfx.instance.play('coin');
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

/// Everything on the boss stage is drawn from shapes: no new art.
class _BossPainter extends CustomPainter {
  _BossPainter({
    required this.birdY,
    required this.monsterY,
    required this.monsterX,
    required this.phase,
    required this.playerId,
    required this.bossId,
    required this.eggs,
    required this.bolts,
    required this.index,
    required this.flash,
  });

  final double birdY;
  final double monsterY;
  final double monsterX;
  final double phase;
  final String playerId;
  final String bossId;
  final List<Offset> eggs;
  final List<Offset> bolts;
  final int index;
  final bool flash;

  static Color tintFor(int index) =>
      _monsterTints[(index - 1).clamp(0, _monsterTints.length - 1)];

  static const _monsterTints = [
    Color(0xFF7C3AED),
    Color(0xFFDC2626),
    Color(0xFF0F766E),
    Color(0xFFB45309),
    Color(0xFF1D4ED8),
    Color(0xFFBE185D),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Sky: a slow gradient that shifts with each boss.
    final tint = tintFor(index);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFF0B1020), Color.lerp(const Color(0xFF0B1020), tint, 0.35)!],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Ground.
    final groundY = h * 0.95;
    canvas.drawRect(Rect.fromLTWH(0, groundY, w, h - groundY),
        Paint()..color = Colors.black.withValues(alpha: 0.35));

    // His own bird, drawn from the same sprite sheet the game flies it with.
    _sprite(canvas, w, h, playerId, w * 0.16, h * (0.08 + birdY * 0.84), w * 0.10,
        flip: false, tint: null);

    // The boss: a big hostile bird from the same sheets, flipped to face him.
    _sprite(canvas, w, h, bossId, w * monsterX, h * (0.08 + monsterY * 0.84), w * 0.115,
        flip: true, tint: tint);

    // Eggs in flight.
    for (final e in eggs) {
      final p = Offset(w * e.dx, h * (0.08 + e.dy * 0.84));
      canvas.drawOval(
          Rect.fromCenter(center: p, width: 16, height: 20),
          Paint()..color = const Color(0xFFFDE68A));
    }

    // Monster bolts.
    for (final b in bolts) {
      final p = Offset(w * b.dx, h * (0.08 + b.dy * 0.84));
      canvas.drawCircle(p, 7, Paint()..color = const Color(0xFFF87171));
      canvas.drawCircle(p, 3, Paint()..color = const Color(0xFFFFF1F2));
    }

    if (flash) {
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h),
          Paint()..color = Colors.white.withValues(alpha: 0.12));
    }
  }

  /// One bird frame, flipped to face left when [flip], tinted when [tint].
  void _sprite(Canvas canvas, double w, double h, String id, double cx, double cy,
      double size, {required bool flip, Color? tint}) {
    final anim = BirdSprites.anim(id);
    if (anim == null) return;
    final beat = math.sin(phase * 2 * math.pi);
    final dh = size * 2.2 * (1 + 0.06 * beat);
    final dw = dh * anim.aspect;
    final frame = ((phase * anim.frames) % anim.frames).floor().clamp(0, anim.frames - 1);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (tint != null) {
      paint.colorFilter = ColorFilter.mode(tint, BlendMode.modulate);
    }
    canvas.save();
    canvas.translate(cx, cy);
    if (flip) canvas.scale(-1, 1);
    canvas.rotate(flip ? 0.06 * beat : 0.12 * beat);
    canvas.drawImageRect(
      anim.atlas,
      anim.rect(frame),
      Rect.fromLTWH(-dw / 2, -dh / 2, dw, dh),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BossPainter old) =>
      old.birdY != birdY ||
      old.monsterY != monsterY ||
      old.eggs.length != eggs.length ||
      old.bolts.length != bolts.length ||
      old.flash != flash;
}
