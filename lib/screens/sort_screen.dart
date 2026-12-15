import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';

/// Egg Sort: coloured eggs stacked in tubes.
///
/// Tap a tube to lift the run of eggs on top of it, tap another tube to pour
/// them in. A pour is allowed into an empty tube or onto the same colour, and
/// only as far as the tube has room. A tube is done when it holds one colour
/// and nothing else. No timer: undo and restart are always there. The round
/// ends when every tube is sorted, or when nothing can move any more.
class SortScreen extends StatefulWidget {
  const SortScreen({super.key, required this.state, this.level = 1});

  final AppState state;
  final int level;

  @override
  State<SortScreen> createState() => _SortScreenState();
}

class _SortScreenState extends State<SortScreen> with SingleTickerProviderStateMixin {
  /// Eggs per tube: four while the board is still teaching, five in the
  /// middle, six from level 19 on. Colours stop at eight from level 6, so this
  /// is what keeps the game rising after that.
  static int capacityFor(int level) => level <= 6 ? 4 : (level <= 18 ? 5 : 6);
  int get capacity => capacityFor(widget.level);

  static const List<Color> _colours = [
    Color(0xFFF87171),
    Color(0xFF60A5FA),
    Color(0xFF34D399),
    Color(0xFFFBBF24),
    Color(0xFFA78BFA),
    Color(0xFFF472B6),
    Color(0xFF22D3EE),
    Color(0xFFFB923C),
  ];

  final math.Random _rand = math.Random();
  late List<List<Color>> _tubes;
  late List<List<Color>> _start;
  final List<List<List<Color>>> _undo = [];
  int? _held;
  int _moves = 0;

  /// Eggs in the air between two tubes, and the animation that carries them.
  final List<_Flight> _flying = [];
  final GlobalKey _stackKey = GlobalKey();
  final List<GlobalKey> _tubeKeys = List.generate(12, (_) => GlobalKey());
  late final AnimationController _fly =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
  bool _over = false;
  bool _won = false;
  bool _saved = false;
  int _earned = 0;
  Timer? _autoOut;

  int get _colourCount => math.min(_colours.length, 3 + (widget.level - 1));
  int get _tubeCount => _colourCount + 2;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  @override
  void dispose() {
    _autoOut?.cancel();
    _fly.dispose();
    super.dispose();
  }

  /// Centre of a tube in the stack's own coordinates, for the flying eggs.
  double _tubeRadius(int index) {
    final box = _tubeKeys[index].currentContext?.findRenderObject() as RenderBox?;
    return box == null ? 20 : box.size.width * 0.34;
  }

  Offset? _tubeCentre(int index) {
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final box = _tubeKeys[index].currentContext?.findRenderObject() as RenderBox?;
    if (stack == null || box == null) return null;
    final global = box.localToGlobal(Offset.zero) +
        Offset(box.size.width / 2, box.size.height * 0.35);
    return stack.globalToLocal(global);
  }

  void _deal() {
    if (kTestQuickWin) {
      // Two colours, and the second tube only needs the one egg from the first.
      _tubes = [
        [_colours[0]],
        [_colours[0], _colours[0], _colours[0]],
        <Color>[],
        <Color>[],
        <Color>[],
      ];
      _start = _copy(_tubes);
      return;
    }
    final eggs = <Color>[];
    for (var c = 0; c < _colourCount; c++) {
      for (var i = 0; i < capacity; i++) {
        eggs.add(_colours[c]);
      }
    }
    // Shuffle until the deal is not already solved and no tube starts finished.
    List<List<Color>>? dealt;
    for (var attempt = 0; attempt < 200; attempt++) {
      eggs.shuffle(_rand);
      final tubes = List.generate(_tubeCount, (_) => <Color>[]);
      for (var t = 0; t < _colourCount; t++) {
        tubes[t] = eggs.sublist(t * capacity, (t + 1) * capacity);
      }
      final anyMixed = tubes.any((t) => t.isNotEmpty && t.any((c) => c != t.first));
      if (anyMixed) {
        dealt = tubes;
        break;
      }
    }
    _tubes = dealt ?? List.generate(_tubeCount, (i) => i < _colourCount ? List.filled(capacity, _colours[i % _colourCount]) : <Color>[]);
    _start = _copy(_tubes);
    _undo.clear();
    _held = null;
    _moves = 0;
    _over = false;
    _won = false;
    _saved = false;
    _earned = 0;
  }

  static List<List<Color>> _copy(List<List<Color>> tubes) =>
      tubes.map((t) => List<Color>.from(t)).toList();

  bool _sorted(List<Color> tube) =>
      tube.isEmpty || (tube.length == capacity && tube.every((c) => c == tube.first));

  bool get _solved => _tubes.every(_sorted);

  /// How many eggs would move from [from] to [to], 0 when the pour is illegal.
  int _pourCount(int from, int to) {
    if (from == to) return 0;
    final src = _tubes[from];
    final dst = _tubes[to];
    if (src.isEmpty) return 0;
    if (dst.length >= capacity) return 0;
    if (dst.isNotEmpty && dst.last != src.last) return 0;
    var run = 1;
    while (run < src.length && src[src.length - 1 - run] == src.last) {
      run++;
    }
    return math.min(run, capacity - dst.length);
  }

  bool get _anyMove {
    for (var a = 0; a < _tubes.length; a++) {
      for (var b = 0; b < _tubes.length; b++) {
        if (a != b && _pourCount(a, b) > 0) return true;
      }
    }
    return false;
  }

  void _tap(int index) {
    if (_over) return;
    if (_held == null) {
      if (_tubes[index].isEmpty) return;
      if (_sorted(_tubes[index])) return; // a finished tube stays put
      setState(() => _held = index);
      Sfx.instance.playCycle('click');
      return;
    }
    if (_held == index) {
      setState(() => _held = null);
      return;
    }
    final from = _held!;
    final pour = _pourCount(from, index);
    if (pour == 0) {
      setState(() => _held = null);
      return;
    }
    final start = _tubeCentre(from);
    final end = _tubeCentre(index);
    final colours = <Color>[];
    setState(() {
      _undo.add(_copy(_tubes));
      for (var i = 0; i < pour; i++) {
        colours.add(_tubes[from].removeLast());
      }
      _held = null;
      _moves++;
      if (start != null && end != null) {
        _flying
          ..clear()
          ..addAll([
            for (var i = 0; i < colours.length; i++)
              _Flight(
                  from: start,
                  to: end,
                  colour: colours[i],
                  order: i,
                  radius: _tubeRadius(from)),
          ]);
      }
    });
    Sfx.instance.playCycle('egg');
    _fly.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        for (final f in _flying) {
          _tubes[index].add(f.colour);
        }
        _flying.clear();
        if (_solved) {
          _won = true;
          _finish();
        } else if (!_anyMove) {
          _finish();
        }
      });
    });
  }

  void _undoMove() {
    if (_over || _undo.isEmpty) return;
    setState(() {
      _tubes = _undo.removeLast();
      _held = null;
      _moves++;
    });
  }

  void _restart() {
    setState(() {
      _tubes = _copy(_start);
      _undo.clear();
      _held = null;
      _moves = 0;
      _over = false;
      _won = false;
      _saved = false;
      _earned = 0;
    });
  }

  void _finish() {
    _over = true; // shows the reward card
    if (_saved) return;
    _saved = true;
    final done = _tubes.where((t) => t.length == capacity && t.every((c) => c == t.first)).length;
    _earned = math.min(40, done + (_won ? 15 : 0));
    Sfx.instance.play(_won ? 'point' : 'lose');
    if (_earned > 0) {
      widget.state.save.eggs += _earned;
      widget.state.save.save().then((_) => widget.state.refresh());
    }
    // Collect is the way out, but a finished round never leaves him sitting on
    // the card: after a few seconds it takes him back to the Games Room itself.
    _autoOut = Timer(const Duration(seconds: 4), () {
      if (mounted) Navigator.of(context).pop(_won);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Stack(
        key: _stackKey,
        children: [
          SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                  const Text('Egg Sort',
                      style: TextStyle(fontFamily: 'Fredoka', fontSize: 20, color: Colors.white)),
                  const Spacer(),
                  Text('level ${widget.level} · $_moves moves',
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final perRow = math.min(_tubeCount, 4);
                  final rows = (_tubeCount / perRow).ceil();
                  final cellW = math.min(box.maxWidth / perRow, 96.0);
                  final cellH = math.min(box.maxHeight / rows, 260.0);
                  return Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      runAlignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 10,
                      children: [
                        for (var i = 0; i < _tubes.length; i++)
                          GestureDetector(
                            key: _tubeKeys[i],
                            onTap: () => _tap(i),
                            child: _Tube(
                              eggs: _tubes[i],
                              capacity: capacity,
                              width: cellW * 0.72,
                              height: cellH * 0.86,
                              lifted: _held == i,
                              done: _sorted(_tubes[i]) && _tubes[i].isNotEmpty,
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _Key(icon: Icons.undo_rounded, label: 'Undo', onTap: _undoMove),
                  const SizedBox(width: 12),
                  _Key(icon: Icons.restart_alt_rounded, label: 'Restart', onTap: _restart),
                ],
              ),
              const SizedBox(height: 8),
              if (!_over)
                Text(_held == null ? 'Tap a tube, then tap where it pours' : 'Now tap the tube to pour into',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11)),
            ],
          ),
        ),
      ),
          if (_over)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.55),
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 30),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_won ? Icons.celebration_rounded : Icons.inbox_rounded,
                            size: 34, color: _won ? const Color(0xFFF59E0B) : kInk),
                        const SizedBox(height: 8),
                        Text(_won ? 'Level ${widget.level} sorted' : 'Nothing left to move',
                            style: const TextStyle(
                                fontFamily: 'Fredoka', fontSize: 20, color: kInk)),
                        const SizedBox(height: 6),
                        Text('+$_earned eggs',
                            style: const TextStyle(
                                fontFamily: 'Fredoka',
                                fontSize: 26,
                                color: Color(0xFFF59E0B))),
                        const SizedBox(height: 4),
                        Text('$_moves moves',
                            style: TextStyle(fontSize: 12, color: kInk.withValues(alpha: 0.6))),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981)),
                            onPressed: () => Navigator.of(context).pop(_won),
                            child: Text(_won ? 'Collect the round' : 'Back to the nest'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_flying.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _fly,
                  builder: (context, _) => CustomPaint(
                    painter: _FlightPainter(flights: _flying, t: _fly.value),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One egg on its way from a tube to another.
class _Flight {
  _Flight({
    required this.from,
    required this.to,
    required this.colour,
    required this.order,
    required this.radius,
  });
  final Offset from;
  final Offset to;
  final Color colour;
  final int order;
  /// Half the size of a resting egg, so a poured egg matches the tube it leaves.
  final double radius;
}

class _FlightPainter extends CustomPainter {
  _FlightPainter({required this.flights, required this.t});
  final List<_Flight> flights;
  final double t;

  /// A poured egg leaves the lip of the source tube, arcs over, and settles
  /// into the destination: lift, flight, landing. [u] is this egg's own 0..1.
  static Offset _point(_Flight f, double u) {
    final up = Offset(f.from.dx, f.from.dy - 26);
    final over = Offset(f.to.dx, f.to.dy - 34);
    if (u < 0.20) {
      final k = Curves.easeOutCubic.transform(u / 0.20);
      return Offset.lerp(f.from, up, k)!;
    }
    if (u < 0.76) {
      final k = Curves.easeInOutCubic.transform((u - 0.20) / 0.56);
      final dx = f.to.dx - f.from.dx;
      final c1 = Offset(f.from.dx + dx * 0.12, up.dy - 58);
      final c2 = Offset(f.from.dx + dx * 0.88, over.dy - 52);
      final a = Offset.lerp(up, c1, k)!;
      final b = Offset.lerp(c1, c2, k)!;
      final c = Offset.lerp(c2, over, k)!;
      final d = Offset.lerp(a, b, k)!;
      final e = Offset.lerp(b, c, k)!;
      return Offset.lerp(d, e, k)!;
    }
    final k = Curves.easeInCubic.transform((u - 0.76) / 0.24);
    // A small squash as it lands, so the egg reads as settling.
    final settle = 1 + 0.10 * math.sin(math.pi * k);
    return Offset.lerp(over, f.to, k)! + Offset(0, settle * 2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = flights.length;
    final step = n > 1 ? math.min(0.09, 0.24 / (n - 1)) : 0.0;
    final span = 1 - step * (n - 1);
    for (final f in flights) {
      final u = ((t - f.order * step) / span).clamp(0.0, 1.0);
      if (u <= 0) continue;
      final p = _point(f, u);
      // Shadow on the tube while the egg is in the air.
      canvas.drawOval(
          Rect.fromCenter(
              center: p + Offset(2, f.radius * 0.9), width: f.radius * 1.8, height: 8),
          Paint()..color = Colors.black.withValues(alpha: 0.18));
      final squash = u > 0.76 ? 1 + 0.16 * math.sin(math.pi * (u - 0.76) / 0.24) : 1.0;
      final w = f.radius * 2 * squash;
      final h = f.radius * 2.3 / squash;
      final rect = Rect.fromCenter(center: p, width: w, height: h);
      canvas.drawOval(rect, Paint()..color = f.colour);
      canvas.drawOval(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Colors.white.withValues(alpha: 0.6));
      canvas.drawOval(
          Rect.fromCenter(
              center: p + Offset(-f.radius * 0.3, -f.radius * 0.35),
              width: f.radius * 0.5,
              height: f.radius * 0.75),
          Paint()..color = Colors.white.withValues(alpha: 0.5));
    }
  }

  @override
  bool shouldRepaint(_FlightPainter old) => old.t != t || old.flights.length != flights.length;
}

class _Tube extends StatelessWidget {
  const _Tube({
    required this.eggs,
    required this.capacity,
    required this.width,
    required this.height,
    required this.lifted,
    required this.done,
  });

  final List<Color> eggs;
  final int capacity;
  final double width;
  final double height;
  final bool lifted;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final eggH = (height - 10) / capacity;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: width,
      height: height,
      transform: Matrix4.translationValues(0, lifted ? -14 : 0, 0),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(width * 0.42), top: const Radius.circular(6)),
        border: Border.all(
          color: lifted ? kYellow : (done ? const Color(0xFF34D399) : Colors.white.withValues(alpha: 0.20)),
          width: lifted ? 3 : 2,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(5, 6, 5, 6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final c in eggs.reversed)
            Padding(
              padding: EdgeInsets.only(bottom: eggH * 0.06),
              child: Container(
                width: width * 0.78,
                height: eggH * 0.88,
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(eggH),
                  boxShadow: [BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: 4, spreadRadius: 0.5)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
