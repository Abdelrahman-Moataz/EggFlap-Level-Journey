import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';

/// The racer: a top-down arcade run on a three-lane road.
///
/// Drag anywhere to steer, the car follows your finger across the lanes.
/// Traffic comes down the road, the speed climbs the longer you last, and the
/// tank drains. Distance is the score; eggs are paid on the way out.
class RacerScreen extends StatefulWidget {
  const RacerScreen({super.key, required this.state, this.level = 1});

  final AppState state;

  /// Which round of Night Run this is: the distance target climbs with it.
  final int level;

  /// Metres he has to reach to win this round. 300 at level 1, +150 a level.
  static int targetFor(int level) => 300 + 60 * (level - 1);

  @override
  State<RacerScreen> createState() => _RacerScreenState();
}

class _RacerScreenState extends State<RacerScreen> {
  static const int lanes = 3;

  /// Road edges and lane centres in screen fractions, the same numbers the
  /// painter uses. Collision must agree with what is drawn, so both read these.
  static const double roadLeft = 0.10;
  static const double roadRight = 0.90;
  static const double carY = 0.88;
  static const double carW = 0.115; // of the width
  static const double carH = 0.085; // of the height

  static double laneCentre(int lane) =>
      roadLeft + (roadRight - roadLeft) * (lane + 0.5) / lanes;

  /// The lane the car is closest to, for spawn spacing.
  static int nearestLane(double x) =>
      (((x - roadLeft) / (roadRight - roadLeft)) * lanes - 0.5).round().clamp(0, lanes - 1);

  Timer? _tick;
  double _carX = 0.5; // 0..1 across the road
  double _targetX = 0.5;
  double _scroll = 0;
  double _speed = 0.42; // screens per second
  double _metres = 0;
  double _fuel = 1;
  bool _over = false;
  bool _won = false;
  bool _saved = false;
  int _earned = 0;
  Timer? _autoOut;

  late final int _target = RacerScreen.targetFor(widget.level);

  final math.Random _rand = math.Random();
  final List<_Traffic> _traffic = [];
  final List<_Pickup> _pickups = [];
  double _spawnIn = 0.9;
  double _grace = 1.6; // no traffic in your own lane at the start
  double _pickIn = 3.2;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 16), (_) => _step(0.016));
  }

  @override
  void dispose() {
    _autoOut?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  void _step(double dt) {
    if (_over) return;
    setState(() {
      _carX += (_targetX - _carX) * math.min(1, dt * 9);
      _scroll += _speed * dt;
      _metres += _speed * dt * 46;
      _speed = math.min(1.5, _speed + dt * 0.012);
      if (_metres >= _target) {
        _finish('Target reached', won: true);
        return;
      }
      _fuel = math.max(0, _fuel - dt * 0.028);

      _grace = math.max(0, _grace - dt);
      _spawnIn -= dt;
      if (_spawnIn <= 0) {
        _spawnIn = math.max(0.32, 1.05 - _speed * 0.35) + _rand.nextDouble() * 0.35;
        var lane = _rand.nextInt(lanes);
        final mine = nearestLane(_carX);
        if (_grace > 0 && lane == mine) lane = (lane + 1) % lanes;
        _traffic.add(_Traffic(lane: lane, y: -0.16, speed: 0.16 + _rand.nextDouble() * 0.12));
      }
      _pickIn -= dt;
      if (_pickIn <= 0) {
        _pickIn = 2.6 + _rand.nextDouble() * 2.4;
        _pickups.add(_Pickup(lane: _rand.nextInt(lanes), y: -0.1));
      }

      for (final t in _traffic) {
        t.y += (_speed - t.speed) * dt;
      }
      for (final p in _pickups) {
        p.y += _speed * dt;
      }
      _traffic.removeWhere((t) => t.y > 1.2);
      _pickups.removeWhere((p) => p.y > 1.2);

      // Pickups: a can tops the tank.
      for (final p in _pickups) {
        if (!p.taken && (p.y - carY).abs() < 0.06 && (laneCentre(p.lane) - _carX).abs() < 0.12) {
          p.taken = true;
          _fuel = math.min(1, _fuel + 0.34);
          Sfx.instance.playCycle('egg');
        }
      }
      _pickups.removeWhere((p) => p.taken);

      // Traffic: the two drawn boxes overlap. Both cars are carW wide and carH
      // tall, so they touch when the centres are within one width (or height)
      // of each other.
      for (final t in _traffic) {
        if ((t.y - carY).abs() < carH && (laneCentre(t.lane) - _carX).abs() < carW) {
          _finish('You hit traffic');
          return;
        }
      }
      if (_fuel <= 0) _finish('Out of fuel');
    });
  }

  void _finish(String reason, {bool won = false}) {
    if (_over) return;
    _over = true;
    _won = won;
    _earned = math.min(40, (_metres / 100).floor() + (_metres >= 1000 ? 20 : 0));
    Sfx.instance.playCycle('lose');
    if (!_saved) {
      _saved = true;
      _payout();
    }
    setState(() => _overReason = reason);
    // Same rule as the other two rooms: a finished round walks him back out.
    _autoOut = Timer(const Duration(seconds: 4), () {
      if (mounted) Navigator.of(context).pop(_won);
    });
  }

  String _overReason = '';

  Future<void> _payout() async {
    if (_earned <= 0) return;
    widget.state.save.eggs += _earned;
    await widget.state.save.save();
    widget.state.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (d) {
          final w = MediaQuery.of(context).size.width;
          setState(() => _targetX = (_targetX + d.delta.dx / w).clamp(0.0, 1.0));
        },
        onTapDown: (d) {
          final w = MediaQuery.of(context).size.width;
          setState(() => _targetX = (d.localPosition.dx / w).clamp(0.0, 1.0));
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _RoadPainter(
                  carX: _carX,
                  scroll: _scroll,
                  speed: _speed,
                  traffic: _traffic,
                  pickups: _pickups,
                  lanes: lanes,
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _Chip(text: 'LEVEL ${widget.level}', tint: kYellow),
                        const SizedBox(width: 8),
                        _Chip(text: '${_metres.round()} / $_target m'),
                        const SizedBox(width: 8),
                        _Chip(text: '${(_speed * 160).round()} km/h'),
                        const Spacer(),
                        _Chip(text: '${_earned} eggs', tint: kYellow),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        height: 10,
                        color: Colors.white24,
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: _fuel.clamp(0.0, 1.0),
                          child: Container(color: _fuel < 0.25 ? const Color(0xFFEF4444) : kYellow),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'level ${widget.level} target $_target m'
                      '${widget.level < 30 ? ' · level ${widget.level + 1} runs ${RacerScreen.targetFor(widget.level + 1)} m' : ' · last level'}',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72), fontSize: 11),
                    ),
                    const Spacer(),
                    if (_over)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_overReason,
                                  style: const TextStyle(fontFamily: 'Fredoka', fontSize: 20, color: kInk)),
                              const SizedBox(height: 6),
                              Text(_won
                                      ? 'level ${widget.level} cleared · next target ${RacerScreen.targetFor(widget.level + 1)} m'
                                      : '${_metres.round()} m of $_target m · +$_earned eggs',
                                  style: TextStyle(fontSize: 14, color: kInk.withValues(alpha: 0.7))),
                              const SizedBox(height: 14),
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(_won),
                                child: Text(_won ? 'Collect the round' : 'Back to the nest'),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.tint = Colors.white});
  final String text;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(color: tint, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

class _Traffic {
  _Traffic({required this.lane, required this.y, required this.speed});
  final int lane;
  double y;
  final double speed;
}

class _Pickup {
  _Pickup({required this.lane, required this.y});
  final int lane;
  double y;
  bool taken = false;
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({
    required this.carX,
    required this.scroll,
    required this.speed,
    required this.traffic,
    required this.pickups,
    required this.lanes,
  });

  final double carX;
  final double scroll;
  final double speed;
  final List<_Traffic> traffic;
  final List<_Pickup> pickups;
  final int lanes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    // Grass either side.
    paint.color = const Color(0xFF14532D);
    canvas.drawRect(Offset.zero & size, paint);
    final roadLeft = size.width * _RacerScreenState.roadLeft;
    final roadRight = size.width * _RacerScreenState.roadRight;
    paint.color = const Color(0xFF334155);
    canvas.drawRect(Rect.fromLTRB(roadLeft, 0, roadRight, size.height), paint);

    // Lane dashes scrolling towards the player.
    paint.color = Colors.white.withValues(alpha: 0.55);
    final dash = size.height * 0.07;
    final gap = size.height * 0.06;
    for (var i = 1; i < lanes; i++) {
      final x = roadLeft + (roadRight - roadLeft) * i / lanes;
      var y = (scroll * size.height * 1.6) % (dash + gap) - (dash + gap);
      while (y < size.height) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x - 3, y, 6, dash), const Radius.circular(3)),
          paint,
        );
        y += dash + gap;
      }
    }

    double laneX(int lane) => size.width * _RacerScreenState.laneCentre(lane);

    // Pickups: fuel cans.
    for (final p in pickups) {
      final c = Offset(laneX(p.lane), p.y * size.height);
      paint.color = kYellow;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 22, height: 26), const Radius.circular(4)),
        paint,
      );
      paint.color = kYellowDeep;
      canvas.drawRect(Rect.fromCenter(center: c.translate(0, -4), width: 10, height: 6), paint);
    }

    // Traffic.
    for (final t in traffic) {
      final c = Offset(laneX(t.lane), t.y * size.height);
      _car(canvas, c, const Color(0xFFEF4444), size);
    }
    // The player's car, at the bottom, leaning with the steering.
    _car(
      canvas,
      Offset(
        size.width *
            (_RacerScreenState.roadLeft +
                (_RacerScreenState.roadRight - _RacerScreenState.roadLeft) * carX),
        size.height * _RacerScreenState.carY,
      ),
      const Color(0xFF38BDF8),
      size,
    );
  }

  void _car(Canvas canvas, Offset c, Color body, Size size) {
    final paint = Paint()..color = body;
    final w = size.width * _RacerScreenState.carW;
    final h = size.height * _RacerScreenState.carH;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w, height: h), Radius.circular(w * 0.24)),
      paint,
    );
    paint.color = const Color(0xFF0F172A);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: c.translate(0, -h * 0.06), width: w * 0.62, height: h * 0.34),
          Radius.circular(w * 0.12)),
      paint,
    );
    paint.color = Colors.white.withValues(alpha: 0.85);
    canvas.drawCircle(c.translate(-w * 0.28, h * 0.36), 3, paint);
    canvas.drawCircle(c.translate(w * 0.28, h * 0.36), 3, paint);
  }

  @override
  bool shouldRepaint(covariant _RoadPainter old) => true;
}
