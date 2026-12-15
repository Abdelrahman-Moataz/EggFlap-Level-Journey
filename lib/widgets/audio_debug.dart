import 'dart:async';

import 'package:flutter/material.dart';

import '../audio.dart';

/// The ?audio=1 readout.
///
/// A phone has no console, so when sound does not come out there is nothing to
/// read. This prints the audio layer's own state on top of the game: whether
/// the context exists and what it says, whether it was built inside a real
/// touch, how many sounds decoded and how many actually started. Off unless
/// the URL asks for it, so players never see it.
class AudioDebugOverlay extends StatefulWidget {
  const AudioDebugOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<AudioDebugOverlay> createState() => _AudioDebugOverlayState();
}

class _AudioDebugOverlayState extends State<AudioDebugOverlay> {
  Timer? _timer;
  String _text = '';

  @override
  void initState() {
    super.initState();
    _text = 'build ${Sfx.instance.buildId}\n${Sfx.instance.debug}';
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      final next = 'build ${Sfx.instance.buildId}\n${Sfx.instance.debug}';
      if (next != _text) setState(() => _text = next);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: 6,
          right: 6,
          top: 6,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xCC000000),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  _text,
                  style: const TextStyle(
                    color: Color(0xFF7CFF7C),
                    fontFamily: 'monospace',
                    fontSize: 11,
                    height: 1.25,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
