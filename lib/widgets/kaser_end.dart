import 'package:flutter/material.dart';

import '../brand.dart';
import '../models.dart';
import 'kaser_avatar.dart';

/// The end of a Daily Kaser Hwa run. Same sky, same type and the same
/// yellow button as the opening screen, so the mode closes where it opened
/// instead of dropping back into the white card the story levels use.
class KaserEndScreen extends StatelessWidget {
  const KaserEndScreen({
    super.key,
    required this.passed,
    required this.eggs,
    required this.best,
    required this.cleared,
    required this.isRecord,
    required this.dayDone,
    required this.onRetry,
    required this.onBack,
  });

  final int passed;
  final int eggs;
  final int best;
  final bool cleared;
  final bool isRecord;
  /// The day's target was met, now or earlier today.
  final bool dayDone;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final verdict = dayDone
        ? 'The day is done. The target was met.'
        : cleared
        ? 'The day is yours.'
        : isRecord && passed > 0
            ? "Today's best. He went further than this morning."
            : best == 0
                ? 'Not one pipe. The sky keeps going.'
                : 'Best today is $best. The sky keeps going.';
    return DecoratedBox(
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
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text('DAILY KASER HWA',
                  style: TextStyle(
                      fontFamily: 'Fredoka',
                      fontSize: 14,
                      letterSpacing: 1.6,
                      color: Colors.white)),
            ),
            const Spacer(),
            Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(42),
                border: Border.all(color: Colors.white.withValues(alpha: 0.30), width: 2),
              ),
              child: const Center(child: KaserAvatar(size: 120)),
            ),
            const SizedBox(height: 14),
            Text(
              cleared ? 'CLEARED' : 'CRASHED',
              style: TextStyle(
                  fontFamily: 'Fredoka',
                  fontSize: 38,
                  height: 1.0,
                  color: cleared ? const Color(0xFFBBF7D0) : Colors.white,
                  shadows: const [Shadow(color: Color(0x33024A6B), offset: Offset(0, 3), blurRadius: 0)]),
            ),
            const SizedBox(height: 10),
            Text('$passed',
                style: const TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 62,
                    height: 1.0,
                    color: Colors.white,
                    shadows: [Shadow(color: Color(0x33024A6B), offset: Offset(0, 3), blurRadius: 0)])),
            Text('PIPES',
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 3,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.85))),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Chip(label: 'EGGS', value: '$eggs'),
                const SizedBox(width: 10),
                _Chip(label: 'BEST TODAY', value: '$best'),
              ],
            ),
            if (dayDone) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kInk, width: 3),
                ),
                child: const Text('DAY DONE',
                    style: TextStyle(
                        fontFamily: 'Fredoka',
                        fontSize: 14,
                        letterSpacing: 2,
                        color: Colors.white)),
              ),
            ],
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: Text(
                verdict,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.88)),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
              child: _BigButton(label: 'RUN AGAIN', onTap: onRetry),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
              child: GestureDetector(
                onTap: onBack,
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kInk, width: 3),
                  ),
                  child: const Text('BACK',
                      style: TextStyle(
                          fontFamily: 'Fredoka',
                          fontSize: 16,
                          letterSpacing: 2,
                          color: Color(0xFF0369A1))),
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
  const _Chip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.30), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.85))),
          const SizedBox(width: 8),
          Text(value,
              style: const TextStyle(
                  fontFamily: 'Fredoka', fontSize: 20, height: 1.0, color: Colors.white)),
        ],
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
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
          boxShadow: const [BoxShadow(color: kInk, offset: Offset(0, 5), blurRadius: 0)],
        ),
        child: Text(label,
            style: const TextStyle(
                fontFamily: 'Fredoka', fontSize: 24, letterSpacing: 2, color: kInk)),
      ),
    );
  }
}
