import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Nasour's own avatar, for the Daily Kaser Hwa screens only.
///
/// He is not in the shop list, so he does not go through the shop's sprite
/// pack: this loads his one atlas itself and plays his flap cycle on a loop.
/// If the atlas cannot be read it falls back to his still frame, so the
/// opening screen is never an empty box.
class KaserAvatar extends StatefulWidget {
  const KaserAvatar({super.key, this.size = 150, this.animate = true});

  final double size;
  final bool animate;

  @override
  State<KaserAvatar> createState() => _KaserAvatarState();
}

class _KaserAvatarState extends State<KaserAvatar> with SingleTickerProviderStateMixin {
  static const int _frames = 8;
  static const int _cols = 3;
  static const double _cellW = 215;
  static const double _cellH = 192;

  ui.Image? _atlas;
  bool _failed = false;

  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await rootBundle.load('assets/birds/anim/bird_16.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      if (!mounted) return;
      setState(() => _atlas = frame.image);
      if (widget.animate) _beat.repeat();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final atlas = _atlas;
    // The still frame is the floor of this tile. The animated atlas is drawn
    // over it once it has decoded, so the box is never empty: not while the
    // atlas is loading, and not if it never arrives. An empty box where the
    // bird should be reads as a broken screen, which is worse than a still one.
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/birds/anim/bird_16_still.webp',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          ),
          if (atlas != null)
            AnimatedBuilder(
              animation: _beat,
              builder: (context, _) {
                final i = (_beat.value * _frames).floor().clamp(0, _frames - 1);
                return CustomPaint(
                  painter: _AtlasPainter(atlas, i, _cols, _cellW, _cellH),
                  size: Size.square(widget.size),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _AtlasPainter extends CustomPainter {
  _AtlasPainter(this.atlas, this.frame, this.cols, this.cellW, this.cellH);

  final ui.Image atlas;
  final int frame;
  final int cols;
  final double cellW;
  final double cellH;

  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(
      (frame % cols) * cellW,
      (frame ~/ cols) * cellH,
      cellW,
      cellH,
    );
    final dst = _fit(size, cellW / cellH);
    canvas.drawImageRect(
      atlas,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  /// Largest rect of the cell's shape that fits, centred.
  Rect _fit(Size size, double aspect) {
    var w = size.width;
    var h = w / aspect;
    if (h > size.height) {
      h = size.height;
      w = h * aspect;
    }
    return Rect.fromLTWH((size.width - w) / 2, (size.height - h) / 2, w, h);
  }

  @override
  bool shouldRepaint(_AtlasPainter old) =>
      old.atlas != atlas || old.frame != frame;
}
