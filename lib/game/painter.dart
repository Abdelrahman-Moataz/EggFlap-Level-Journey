import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'engine.dart';

/// Draws the whole game on a canvas. Everything is drawn in the engine's
/// logical 400-unit-wide space and scaled to the real screen here.
class GamePainter extends CustomPainter {
  GamePainter(this.game);

  final EggGame game;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / EggGame.logicalWidth;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);

    final w = game.width;
    final h = game.height;
    final theme = game.theme;

    // The screen shakes after a crash.
    if (game.shake > 0) {
      final s = game.shake * h * 0.012;
      canvas.translate((math.Random().nextDouble() - 0.5) * s, (math.Random().nextDouble() - 0.5) * s);
    }

    _sky(canvas, w, h);
    _scenery(canvas, w, h);
    _hills(canvas, w, h);
    _pipes(canvas, w, h);
    _ground(canvas, w, h);
    _particles(canvas);
    _bird(canvas);
    _popups(canvas);

    if (game.flash > 0) {
      canvas.drawRect(
        Rect.fromLTWH(-20, -20, w + 40, h + 40),
        Paint()..color = const Color(0xFFFF5050).withValues(alpha: game.flash * 0.35),
      );
    }

    // Night world gets a soft vignette so the neon pipes pop.
    if (theme.night) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()
          ..shader = RadialGradient(
            center: Alignment.center,
            radius: 0.9,
            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.35)],
          ).createShader(Rect.fromLTWH(0, 0, w, h)),
      );
    }

    canvas.restore();
  }

  void _sky(Canvas canvas, double w, double h) {
    final theme = game.theme;
    final rect = Rect.fromLTWH(-20, -20, w + 40, h + 40);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [theme.skyTop, theme.skyBottom],
        ).createShader(rect),
    );
  }

  void _scenery(Canvas canvas, double w, double h) {
    final theme = game.theme;
    if (theme.night) {
      for (final s in game.stars) {
        final tw = 0.55 + 0.45 * math.sin(game.time * 2 + s.tw);
        canvas.drawCircle(Offset(s.x, s.y), s.r, Paint()..color = Colors.white.withValues(alpha: tw));
      }
      // Moon with a bite taken out of it.
      canvas.drawCircle(Offset(w * 0.78, h * 0.14), h * 0.045, Paint()..color = const Color(0xFFFEF3C7));
      canvas.drawCircle(Offset(w * 0.80, h * 0.128), h * 0.042, Paint()..color = theme.skyTop);
    } else {
      final paint = Paint()..color = Colors.white.withValues(alpha: 0.75);
      for (final c in game.clouds) {
        final r = h * 0.05 * c.s;
        canvas.drawCircle(Offset(c.x, c.y), r, paint);
        canvas.drawCircle(Offset(c.x + r * 0.9, c.y + r * 0.1), r * 0.75, paint);
        canvas.drawCircle(Offset(c.x - r * 0.9, c.y + r * 0.15), r * 0.65, paint);
      }
    }
  }

  void _hills(Canvas canvas, double w, double h) {
    final theme = game.theme;
    _hillLayer(canvas, w, h, theme.hillDark, h * 0.70, h * 0.055, game.bgScroll * 0.35, 1.0, 0.55);
    _hillLayer(canvas, w, h, theme.hill, h * 0.80, h * 0.045, game.bgScroll * 0.9, 1.35, 0.85);
  }

  void _hillLayer(Canvas canvas, double w, double h, Color color, double baseY, double amp, double phase, double freq, double alpha) {
    final path = Path()..moveTo(-20, h + 20);
    for (var x = -20.0; x <= w + 20; x += 6) {
      final y = baseY +
          math.sin(x * 0.010 * freq + phase) * amp +
          math.sin(x * 0.027 * freq + phase * 1.7) * amp * 0.45;
      path.lineTo(x, y);
    }
    path
      ..lineTo(w + 20, h + 20)
      ..close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
  }

  void _pipes(Canvas canvas, double w, double h) {
    final theme = game.theme;
    for (final pipe in game.pipes) {
      _pipeBody(canvas, pipe.x, -1000, game.pipeW, pipe.top + 1000, theme.pipe, theme.pipeDark, theme.pipeLight, h, top: true);
      _pipeBody(canvas, pipe.x, pipe.top + pipe.gap, game.pipeW, h - (pipe.top + pipe.gap), theme.pipe, theme.pipeDark, theme.pipeLight, h, top: false);
      if (pipe.hasEgg && !pipe.eggTaken) {
        final ey = pipe.eggY + math.sin(game.time * 2 + pipe.eggBob) * h * 0.008;
        _egg(canvas, pipe.x + game.pipeW / 2, ey, h * 0.021);
      }
    }
  }

  void _pipeBody(Canvas canvas, double x, double y, double pw, double ph, Color base, Color dark, Color light, double h, {required bool top}) {
    if (ph <= 0) return;
    final rect = Rect.fromLTWH(x, y, pw, ph);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [dark, base, light, dark],
          stops: const [0, 0.35, 0.75, 1],
        ).createShader(rect),
    );
    canvas.drawRect(rect, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Colors.black.withValues(alpha: 0.25));

    // The cap sits at the gap end of the pipe.
    final capH = math.min(h * 0.035, 26.0);
    final capY = top ? (y + ph - capH) : y;
    final capRect = Rect.fromLTWH(x - pw * 0.08, capY, pw * 1.16, capH);
    canvas.drawRect(
      capRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [dark, base, light, dark],
          stops: const [0, 0.35, 0.75, 1],
        ).createShader(capRect),
    );
    canvas.drawRect(capRect, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Colors.black.withValues(alpha: 0.25));
  }

  void _egg(Canvas canvas, double x, double y, double r) {
    final glow = 0.55 + 0.45 * math.sin(game.time * 3);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: r * 1.56, height: r * 2),
      Paint()
        ..color = const Color(0xFFFDE047)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * glow),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: r * 1.56, height: r * 2),
      Paint()..color = const Color(0xFFFDE047),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x - r * 0.25, y - r * 0.3), width: r * 0.44, height: r * 0.64),
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: r * 1.56, height: r * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x80B47800),
    );
  }

  void _ground(Canvas canvas, double w, double h) {
    final theme = game.theme;
    final groundH = h * 0.055;
    canvas.drawRect(Rect.fromLTWH(0, h - groundH, w, groundH), Paint()..color = theme.ground);
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.18);
    final offset = (game.time * 60) % 24;
    for (var x = -24.0; x < w + 24; x += 24) {
      canvas.drawRect(Rect.fromLTWH(x - offset, h - groundH, 12, groundH), stripe);
    }
  }

  void _particles(Canvas canvas) {
    for (final p in game.particles) {
      final alpha = (p.life / p.max).clamp(0.0, 1.0);
      canvas.drawCircle(Offset(p.x, p.y), p.r, Paint()..color = p.color.withValues(alpha: alpha));
    }
  }

  void _popups(Canvas canvas) {
    for (final p in game.popups) {
      final alpha = (p.life / 0.9 * 1.6).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: p.text,
          style: TextStyle(
            color: p.color.withValues(alpha: alpha),
            fontSize: game.height * 0.026,
            fontWeight: FontWeight.w700,
            fontFamily: 'Fredoka',
            shadows: const [Shadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(p.x - tp.width / 2, p.y - tp.height / 2));
    }
  }

  void _bird(Canvas canvas) {
    final r = game.birdR;
    canvas.save();
    canvas.translate(game.birdX, game.birdY);
    canvas.rotate(game.rot);

    // body
    final bodyRect = Rect.fromCircle(center: Offset.zero, radius: r);
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.35),
          radius: 1.1,
          colors: [Colors.white, game.character.color, game.character.color],
          stops: const [0, 0.25, 1],
        ).createShader(bodyRect),
    );
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, r * 0.09)
        ..color = Colors.black.withValues(alpha: 0.35),
    );

    // wing, flapping right after a tap
    canvas.save();
    canvas.translate(-r * 0.15, r * 0.05);
    canvas.rotate(game.wingT > 0 ? -0.9 : 0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-r * 0.15, r * 0.1), width: r * 1.24, height: r * 0.68),
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.restore();

    // eye
    canvas.drawCircle(Offset(r * 0.34, -r * 0.28), r * 0.33, Paint()..color = Colors.white);
    if (game.phase == GamePhase.dead) {
      final p = Paint()
        ..color = const Color(0xFF111827)
        ..strokeWidth = math.max(1.5, r * 0.1)
        ..strokeCap = StrokeCap.round;
      final cx = r * 0.34, cy = -r * 0.28, s = r * 0.18;
      canvas.drawLine(Offset(cx - s, cy - s), Offset(cx + s, cy + s), p);
      canvas.drawLine(Offset(cx + s, cy - s), Offset(cx - s, cy + s), p);
    } else {
      canvas.drawCircle(Offset(r * 0.44, -r * 0.28), r * 0.16, Paint()..color = const Color(0xFF111827));
    }

    // beak
    final beak = Path()
      ..moveTo(r * 0.82, r * 0.02)
      ..lineTo(r * 1.42, r * 0.16)
      ..lineTo(r * 0.82, r * 0.34)
      ..close();
    canvas.drawPath(beak, Paint()..color = const Color(0xFFF97316));
    canvas.drawPath(
      beak,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black.withValues(alpha: 0.25),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => true;
}
