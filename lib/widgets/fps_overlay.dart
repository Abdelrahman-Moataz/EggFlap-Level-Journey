import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../perf.dart';

/// A small frame-time readout, hidden unless the player turns it on from the
/// pause menu. Current frame rate, the average over the last few seconds, and
/// the worst frame in that window.
class FpsOverlay extends StatefulWidget {
  const FpsOverlay({super.key});

  @override
  State<FpsOverlay> createState() => _FpsOverlayState();
}

class _FpsOverlayState extends State<FpsOverlay> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  Duration _sinceText = Duration.zero;
  final List<double> _ms = [];
  /// The last eight frames slower than 40 ms, oldest first, so a regular gap
  /// and a gap that follows an event look different on the screen.
  final List<double> _slow = [];
  /// Every frame in the last ten seconds, for the over-100 ms count.
  final List<double> _window = [];
  double _windowS = 0;
  double _stepWorst = 0;
  double _paintWorst = 0;
  double _current = 0;
  double _avg = 0;
  double _worst = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration now) {
    final delta = now - _last;
    _last = now;
    if (delta.inMicroseconds <= 0) return;
    final ms = delta.inMicroseconds / 1000.0;
    if (ms > 250) return;
    _ms.add(ms);
    if (_ms.length > 240) _ms.removeAt(0);
    if (ms > 40) {
      _slow.add(ms);
      if (_slow.length > 8) _slow.removeAt(0);
    }
    if (Perf.prof) {
      if (Perf.stepMs > _stepWorst) _stepWorst = Perf.stepMs;
      if (Perf.paintMs > _paintWorst) _paintWorst = Perf.paintMs;
    }
    _window.add(ms);
    _windowS += ms / 1000.0;
    while (_windowS > 10 && _window.isNotEmpty) {
      _windowS -= _window.removeAt(0) / 1000.0;
      if (_window.isEmpty) {
        _stepWorst = 0;
        _paintWorst = 0;
      }
    }
    _sinceText += delta;
    if (_sinceText < const Duration(milliseconds: 350)) return;
    _sinceText = Duration.zero;
    final sum = _ms.fold<double>(0, (a, b) => a + b);
    setState(() {
      _current = 1000 / ms;
      _avg = _ms.isEmpty ? 0 : 1000 / (sum / _ms.length);
      _worst = _ms.isEmpty ? 0 : _ms.reduce((a, b) => a > b ? a : b);
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '${_current.round()} fps  avg ${_avg > 0 ? (1000 / _avg).toStringAsFixed(1) : '-'} ms  worst ${_worst.round()} ms\n'
          '>40: ${_slow.isEmpty ? '-' : _slow.map((e) => e.round()).join(' ')}\n'
          '>100: ${_window.where((m) => m > 100).length} in 10s  ${Perf.label}'
          '${Perf.prof ? '\nstep ${_stepWorst.toStringAsFixed(1)} ms  paint ${_paintWorst.toStringAsFixed(1)} ms' : ''}',
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            color: Colors.white,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}
