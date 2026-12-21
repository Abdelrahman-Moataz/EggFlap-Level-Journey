import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'draw_count.dart';
import 'engine.dart';
import 'environments.dart';
import '../perf.dart';
import 'sprites.dart';

/// Draws the whole game on a canvas. Everything is drawn in the engine's
/// logical 400-unit-wide space and scaled to the real screen here.
class GamePainter extends CustomPainter {
  GamePainter(this.game, {Listenable? repaint}) : super(repaint: repaint);

  final EggGame game;

  @override
  void paint(Canvas canvas, Size size) {
    // ?draw=0: paint nothing at all, but keep the level running. It separates
    // the cost of drawing from the cost of having a frame at all.
    if (!Perf.draw) return;
    if (Perf.opt2) {
      DrawStats.reset();
      canvas = CountingCanvas(canvas);
    }
    final sw = Perf.prof > 0 ? (Stopwatch()..start()) : null;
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
    _eggstarSky(canvas, w, h);
    if (Perf.bg) {
      _sceneryFar(canvas, w, h);
      _hills(canvas, w, h);
      _sceneryNear(canvas, w, h);
    }
    _finishGate(canvas, w, h);
    if (game.finale) _finale(canvas, w, h);
    // The pipes break and fall for about four tenths of a second before they
    // are gone: vanishing instantly reads as a bug.
    if (game.miniBurst) {
      if (game.miniT < 0.45) {
        canvas.save();
        final k = (game.miniT / 0.45).clamp(0.0, 1.0);
        canvas.translate(0, h * 0.60 * k * k);
        _pipes(canvas, w, h);
        canvas.restore();
      }
    } else {
      _pipes(canvas, w, h);
    }
    if (game.miniBurst) {
      // Over the pipes, never behind them: a pipe still falling through the
      // break must not slice the egg. The bird goes in first so the shell
      // closes in front of it and swallows it.
      _bird(canvas, w, h);
      _miniEgg(canvas, w, h);
    }
    _ground(canvas, w, h);
    if (Perf.fx) {
      _ambient(canvas, w, h);
      _particles(canvas);
    }
    if (!game.miniBurst) _bird(canvas, w, h);
    if (game.shieldBreak > 0) _shieldBreak(canvas, w, h);
    if (Perf.fx) _popups(canvas);

    // The dark places: a hole of light around the bird and nothing outside it.
    // Drawn over everything so the pipes he has not reached yet are hidden -
    // the level still plays exactly as it would in daylight.
    final dark = game.level.dark;
    if (dark > 0) {
      final r = h * (0.62 - 0.44 * dark);
      final c = Offset(game.birdX, game.birdY);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()
          ..shader = RadialGradient(
            center: Alignment(
              (c.dx / w) * 2 - 1,
              (c.dy / h) * 2 - 1,
            ),
            radius: (r / w) * 2,
            colors: [
              Colors.black.withValues(alpha: 0.0),
              Colors.black.withValues(alpha: 0.0),
              Colors.black.withValues(alpha: 0.93 * dark + 0.04),
              Colors.black.withValues(alpha: 0.97),
            ],
            stops: const [0.0, 0.55, 1.0, 1.6],
          ).createShader(Rect.fromLTWH(0, 0, w, h)),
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

    if (game.flash > 0) {
      canvas.drawRect(
        Rect.fromLTWH(-20, -20, w + 40, h + 40),
        Paint()
          ..color = (game.finale
                  ? const Color(0xFFFFFFFF)
                  : game.phase == GamePhase.cleared
                      ? const Color(0xFFFDE047)
                      : const Color(0xFFFF5050))
              .withValues(alpha: game.flash * (game.finale ? 0.42 : 0.35)),
      );
    }
    // A shield taking the hit is blue, never the red of dying.
    if (game.shieldFlash > 0) {
      canvas.drawRect(
        Rect.fromLTWH(-20, -20, w + 40, h + 40),
        Paint()..color = const Color(0xFF7DD3FC).withValues(alpha: game.shieldFlash * 0.30),
      );
    }

    canvas.restore();
    if (sw != null) Perf.paintMs = sw.elapsedMicroseconds / 1000.0;
  }

  static final Map<String, Shader> _shaderCache = {};

  Shader _cached(String key, Shader Function() build) =>
      _shaderCache.putIfAbsent(key, build);

  /// The last level shows what it is climbing toward: the Eggstar, small and
  /// high in the sky, behind everything else. During the finale the real one
  /// takes over, so this steps aside.
  void _eggstarSky(Canvas canvas, double w, double h) {
    if (game.level.id < kTotalLevels || game.finale) return;
    final c = Offset(w * 0.5, h * 0.155);
    final ew = w * 0.105;
    final eh = ew * 1.30;
    // Light, not paint: the additive halo keeps the Eggstar luminous even
    // under the night vignette that dims everything else at the edges.
    final halo = Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [
        const Color(0xB3FFF3C4),
        const Color(0x7AFBBF24),
        const Color(0x2EFDE68A),
        const Color(0x00FBBF24),
      ], stops: const [0.0, 0.32, 0.62, 1.0])
          .createShader(Rect.fromCircle(center: c, radius: ew * 5.2));
    canvas.drawCircle(c, ew * 5.2, halo);
    // A tighter, hotter core so the star reads as a light source from a
    // glance, not as a pale egg stuck on the sky.
    canvas.drawCircle(
      c,
      ew * 1.5,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [
          const Color(0x99FFFFFF),
          const Color(0x33FFF3C4),
          const Color(0x00FFF3C4),
        ], stops: const [0.0, 0.5, 1.0])
            .createShader(Rect.fromCircle(center: c, radius: ew * 1.5)),
    );
    canvas.drawPath(_eggPath(c, ew, eh), Paint()..shader = _eggShader(c, ew, eh));
    // Lift the shell itself toward gold: the sky is dark and the shell shader
    // alone reads olive at this size.
    canvas.drawPath(
      _eggPath(c, ew, eh),
      Paint()
        ..blendMode = BlendMode.plus
        ..color = const Color(0x4DFBBF24),
    );
    // A little light inside the shell so it stays readable against the night
    // sky rather than sinking into it.
    canvas.drawPath(
      _eggPath(c, ew, eh),
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [
          const Color(0xC4FFFFFF),
          const Color(0x55FFE9A3),
          const Color(0x00FFFFFF),
        ], stops: const [0.0, 0.55, 1.0])
            .createShader(Rect.fromCircle(center: c, radius: ew * 1.1)),
    );
    final seam = Paint()
      ..color = const Color(0x8C7A4A06)
      ..strokeWidth = math.max(1.0, ew * 0.035)
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(c.dx - ew * 0.30, c.dy + eh * 0.02)
      ..lineTo(c.dx + ew * 0.30, c.dy - eh * 0.04);
    canvas.drawPath(path, seam);
  }

  void _sky(Canvas canvas, double w, double h) {
    final theme = game.theme;
    final rect = Rect.fromLTWH(-20, -20, w + 40, h + 40);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = _cached('sky-${theme.skyTop.toARGB32()}-${theme.skyBottom.toARGB32()}-${w.round()}-${h.round()}', () =>
            LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [theme.skyTop, theme.skyBottom],
            ).createShader(rect)),
    );

    // A slow, soft light that drifts across the sky. It never repeats within a
    // run, so the background reads as alive without anything racing past.
    if (!theme.night) {
      final t = game.scrollPx * 0.004;
      final cx = w * (0.72 + 0.10 * math.sin(t * 0.35));
      final cy = h * (0.14 + 0.05 * math.cos(t * 0.22));
      final radius = w * 0.62;
      canvas.save();
      canvas.translate(cx, cy);
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..shader = _cached('light-${w.round()}-${radius.round()}', () => RadialGradient(
                colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0.0)],
                stops: const [0, 1],
              ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius))),
      );
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------------
  // Scenery. Each environment grows its own props at two depths, plus its own
  // ambient drift (petals, leaves, snow, sand, bubbles). The props are
  // recorded into a picture per scroll bucket, the same trick the hills use,
  // so a frame costs one drawPicture per layer instead of dozens of paths.
  static final Map<String, ui.Picture> _propPics = {};

  static double _seed(int i) {
    final x = math.sin(i * 12.9898) * 43758.5453;
    return x - x.floorToDouble();
  }

  void _sceneryFar(Canvas canvas, double w, double h) {
    final env = game.theme;
    switch (env.scenery) {
      case Scenery.reef:
        _waterLight(canvas, w, h);
        _propLayer(canvas, w, h, far: true);
        return;
      case Scenery.peaks:
        _mountainRange(canvas, w, h);
      case Scenery.coast:
        _sunAndGlint(canvas, w, h);
      case Scenery.dunes:
        _hazySun(canvas, w, h);
      case Scenery.marsh:
        _moonAndMist(canvas, w, h);
      case Scenery.town:
        _townSkyline(canvas, w, h);
      case Scenery.cinder:
        _volcanoGlow(canvas, w, h);
      case Scenery.aurora:
        _auroraBands(canvas, w, h);
      case Scenery.star:
        _starField(canvas, w, h);
      case Scenery.falls:
        _fallsMist(canvas, w, h);
      case Scenery.mesa:
        _mesaButtes(canvas, w, h);
      case Scenery.storm:
        _stormBank(canvas, w, h);
      case Scenery.cave:
        _caveGlow(canvas, w, h);
      case Scenery.clouds:
        _cloudBanks(canvas, w, h);
      default:
        break;
    }
    _airColumns(canvas, w, h);
    _propLayer(canvas, w, h, far: true);
  }

  /// The place's own air, drawn where it actually pushes: lanes of streaks
  /// climbing through a rising column and falling through a sinking one, with
  /// the calm stretches between them left empty. The columns sit at the same
  /// distances apart the engine pushes at, so what the player sees and what
  /// moves them are the same thing.
  void _airColumns(Canvas canvas, double w, double h) {
    final lv = game.level;
    if (lv.updraft == 0 && lv.downdraft == 0) {
      _lightning(canvas, w, h);
      return;
    }
    final period = w * 0.92;
    // The same period and band the engine pushes with, so the streaks sit
    // exactly where the force is.
    final band = period * 0.46;
    // White streaks on a dark place, deep teal on a pale one, so the wind
    // reads either way instead of disappearing into the sky.
    final pale = game.theme.skyTop.computeLuminance() > 0.55;
    final ink = pale ? const Color(0xFF0B3B4A) : Colors.white;
    const lanes = 26;
    for (var i = 0; i < lanes; i++) {
      final baseX = w * (i + 0.5) / lanes;
      final worldX = game.scrollPx + baseX;
      final column = (worldX / period).floor();
      final offset = ((worldX % period) - period / 2).abs();
      final rising = column.isEven;
      final edge = offset < band / 2 ? 1 - offset / (band / 2) : 0.0;
      final strength = edge * (rising ? lv.updraft : lv.downdraft);
      final climb = strength > 0 ? (rising ? -1.0 : 1.0) : (i.isEven ? -0.35 : 0.35);
      final speed = h * (0.24 + 0.34 * strength) * climb;
      for (var k = 0; k < 2; k++) {
        final travel = (game.time * speed + i * 137.0 + k * h * 0.58) % (h * 1.2);
        final y = travel < 0 ? travel + h * 1.2 : travel;
        final len = h * (0.045 + 0.075 * strength);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(baseX - w * 0.007, y - h * 0.1, w * 0.014, len),
            Radius.circular(w * 0.007),
          ),
          Paint()..color = ink.withValues(alpha: 0.035 + 0.34 * strength),
        );
      }
    }
  }

  /// A lightning place jolts on a slow beat: the sky lights up and a bolt
  /// cracks down, so the shove the bird takes is something you saw coming.
  void _lightning(Canvas canvas, double w, double h) {
    final lv = game.level;
    if (lv.lightning <= 0) return;
    final beat = (game.time % 3.4) / 3.4;
    if (beat > 0.16) return;
    final k = math.sin(beat / 0.16 * math.pi);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = Colors.white.withValues(alpha: 0.18 * k * lv.lightning),
    );
    final which = (game.time / 3.4).floor() % 3;
    final bx = w * (0.22 + 0.28 * which);
    final bolt = Path()..moveTo(bx, 0);
    for (var i = 1; i <= 7; i++) {
      bolt.lineTo(bx + (i.isEven ? 1 : -1) * w * 0.035, h * 0.055 * i);
    }
    canvas.drawPath(
      bolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.030
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9)
        ..color = const Color(0xFFFFF6C2).withValues(alpha: 0.45 * k),
    );
    canvas.drawPath(
      bolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.013
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFBE0).withValues(alpha: 0.95 * k),
    );
  }

  void _sceneryNear(Canvas canvas, double w, double h) {
    _propLayer(canvas, w, h, far: false);
  }

  /// The sun sits low and the water glints under it. No sky clouds: the user
  /// does not want any.
  void _sunAndGlint(Canvas canvas, double w, double h) {
    final sun = Offset(w * 0.74, h * 0.19);
    final r = h * 0.075;
    canvas.drawCircle(
      sun,
      r * 2.6,
      Paint()
        ..shader = _cached('sun-glow-${r.round()}', () => RadialGradient(
              colors: [const Color(0xFFFFF3C4).withValues(alpha: 0.55), const Color(0xFFFFF3C4).withValues(alpha: 0)],
              stops: const [0.3, 1],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 2.6))),
    );
    canvas.drawCircle(sun, r, Paint()..color = const Color(0xFFFFF7DA));
    // Glints on the water: short horizontal dashes that shimmer.
    final baseY = h * 0.60;
    for (var i = 0; i < 14; i++) {
      final r1 = _seed(i * 17 + 5);
      final r2 = _seed(i * 23 + 9);
      final y = baseY + r2 * h * 0.16;
      final x = w * 0.74 + math.sin(game.time * 1.1 + i) * w * 0.14 - r1 * w * 0.1;
      final len = w * (0.02 + r1 * 0.05);
      canvas.drawRect(
        Rect.fromLTWH(x, y, len, math.max(1.0, h * 0.004)),
        Paint()..color = Colors.white.withValues(alpha: 0.18 + 0.22 * math.sin(game.time * 2 + i).abs()),
      );
    }
  }

  /// The falls: bright water dropping behind the pipes, with a lip where it
  /// spills over, bands travelling down it, foam where it lands and a drifting
  /// mist. Pale blue-white so it reads as water, not as a recoloured hill.
  void _fallsMist(Canvas canvas, double w, double h) {
    const water = Color(0xFFEAF9FF);
    for (var i = 0; i < 2; i++) {
      final x = w * (i == 0 ? 0.14 : 0.60);
      final sheetW = w * 0.14;
      final top = h * 0.09;
      final bottom = h * 0.66;
      final rect = Rect.fromLTWH(x, top, sheetW, bottom - top);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              water.withValues(alpha: 0.66),
              water.withValues(alpha: 0.44),
              water.withValues(alpha: 0.24),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
      for (final ex in [x, x + sheetW - w * 0.016]) {
        canvas.drawRect(
          Rect.fromLTWH(ex, top, w * 0.016, bottom - top),
          Paint()..color = water.withValues(alpha: 0.55),
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - w * 0.014, top - h * 0.013, sheetW + w * 0.028, h * 0.026),
          Radius.circular(h * 0.013),
        ),
        Paint()..color = water.withValues(alpha: 0.82),
      );
      for (var k = 0; k < 6; k++) {
        final sx = x + sheetW * (0.10 + 0.145 * k);
        final ph = (game.time * 0.55 + k * 0.17 + i * 0.3) % 1.0;
        final fade = math.sin(ph * math.pi).clamp(0.0, 1.0);
        canvas.drawRect(
          Rect.fromLTWH(sx, top + ph * (bottom - top) * 0.88, w * 0.009, h * 0.11),
          Paint()..color = water.withValues(alpha: 0.34 * fade),
        );
      }
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x + sheetW / 2, bottom),
          width: sheetW * 1.6,
          height: h * 0.032,
        ),
        Paint()..color = water.withValues(alpha: 0.80),
      );
      for (var m = 0; m < 4; m++) {
        final ph = (game.time * 0.30 + m * 0.25 + i * 0.5) % 1.0;
        canvas.drawCircle(
          Offset(x + sheetW * (0.10 + 0.08 * m), bottom - h * 0.02 - ph * h * 0.06),
          h * (0.030 + 0.022 * ph),
          Paint()..color = water.withValues(alpha: 0.22 * (1 - ph)),
        );
      }
    }
  }

  /// Red rock buttes standing on the horizon.
  void _mesaButtes(Canvas canvas, double w, double h) {
    final env = game.theme;
    final baseY = h * 0.80;
    for (var i = 0; i < 4; i++) {
      final r1 = _seed(i * 31 + 5);
      final bw = w * (0.14 + r1 * 0.10);
      final bh = h * (0.10 + _seed(i * 17 + 9) * 0.12);
      final x = w * (0.06 + i * 0.26);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, baseY - bh, bw, bh + h * 0.2),
          Radius.circular(w * 0.02),
        ),
        Paint()..color = env.hill.withValues(alpha: 0.45),
      );
    }
  }

  /// A low storm ceiling with rain coming off it.
  void _stormBank(Canvas canvas, double w, double h) {
    final env = game.theme;
    // A storm cloud built from lobes with a lit top and a heavy flat
    // underside, so it has a shape of its own instead of reading as one grey
    // blob against one grey sky.
    for (var c = 0; c < 3; c++) {
      final rc = _seed(c * 71 + 3);
      final baseY = h * (0.085 + c * 0.045) + rc * h * 0.02;
      final scale = 0.9 + rc * 0.5;
      final lobes = 4 + (c % 2);
      final lobeW = w * 0.16 * scale;
      final startX = w * (c * 0.34 - 0.06) + rc * w * 0.05;
      canvas.drawRect(
        Rect.fromLTWH(startX, baseY, lobeW * lobes * 0.9, h * 0.028),
        Paint()..color = env.hillDark.withValues(alpha: 0.85),
      );
      for (var i = 0; i < lobes; i++) {
        final r1 = _seed(c * 97 + i * 13 + 5);
        final cx = startX + lobeW * (i + 0.5);
        final cy = baseY - h * 0.008 + r1 * h * 0.018;
        final r = lobeW * (0.55 + r1 * 0.35);
        canvas.drawCircle(
          Offset(cx, cy),
          r,
          Paint()..color = env.hillDark.withValues(alpha: 0.92),
        );
        canvas.drawCircle(
          Offset(cx - r * 0.18, cy - r * 0.32),
          r * 0.60,
          Paint()..color = env.accent.withValues(alpha: 0.10),
        );
      }
    }
    // Rain: longer, brighter and slanted with the crosswind, so the weather
    // reads as weather rather than as haze.
    for (var i = 0; i < 46; i++) {
      final r1 = _seed(i * 13 + 1);
      final r2 = _seed(i * 29 + 3);
      final t = (game.time * 0.9 + r2) % 1.0;
      final x = r1 * w;
      final y = h * 0.14 + t * h * 0.74;
      canvas.drawLine(
        Offset(x, y),
        Offset(x - w * 0.020, y + h * 0.075),
        Paint()
          ..strokeWidth = math.max(1.2, h * 0.0026)
          ..color = Colors.white.withValues(alpha: 0.50),
      );
    }
  }

  /// Cave light: a soft glow from below and stalactites over the top.
  void _caveGlow(Canvas canvas, double w, double h) {
    final env = game.theme;
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.55, w, h * 0.45),
      Paint()
        ..shader = _cached('cave-glow-${h.round()}', () => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [env.accent.withValues(alpha: 0), env.accent.withValues(alpha: 0.18)],
            ).createShader(Rect.fromLTWH(0, h * 0.55, w, h * 0.45))),
    );
    for (var i = 0; i < 7; i++) {
      final r1 = _seed(i * 37 + 11);
      final x = (i / 7) * w + r1 * w * 0.08;
      final len = h * (0.03 + r1 * 0.05);
      final path = Path()
        ..moveTo(x - w * 0.03, 0)
        ..lineTo(x, len)
        ..lineTo(x + w * 0.03, 0)
        ..close();
      canvas.drawPath(path, Paint()..color = env.hillDark.withValues(alpha: 0.85));
    }
  }

  /// The cloud sea: soft banks below, a high haze above.
  void _cloudBanks(Canvas canvas, double w, double h) {
    for (var i = 0; i < 6; i++) {
      final r1 = _seed(i * 43 + 13);
      final r2 = _seed(i * 19 + 5);
      final cx = w * (i / 6) + r1 * w * 0.12;
      final cy = h * (0.80 + r2 * 0.12);
      for (var k = 0; k < 3; k++) {
        canvas.drawCircle(
          Offset(cx + (k - 1) * w * 0.05, cy - (k == 1 ? h * 0.018 : 0)),
          w * (k == 1 ? 0.075 : 0.055),
          Paint()..color = Colors.white.withValues(alpha: 0.75),
        );
      }
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.30),
      Paint()
        ..shader = _cached('cloud-haze-${h.round()}', () => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white.withValues(alpha: 0.30), Colors.white.withValues(alpha: 0)],
            ).createShader(Rect.fromLTWH(0, 0, w, h * 0.30))),
    );
  }

  /// Night over the marsh: a low moon and bands of mist lying on the water.
  void _moonAndMist(Canvas canvas, double w, double h) {
    final env = game.theme;
    final moon = Offset(w * 0.24, h * 0.15);
    final r = h * 0.042;
    canvas.drawCircle(
      moon,
      r * 3.2,
      Paint()
        ..shader = _cached('marsh-moon-${r.round()}', () => RadialGradient(
              colors: [env.accent.withValues(alpha: 0.30), env.accent.withValues(alpha: 0)],
              stops: const [0.25, 1],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 3.2))),
    );
    canvas.drawCircle(moon, r, Paint()..color = const Color(0xFFFDF6D8));
    for (var i = 0; i < 3; i++) {
      final y = h * (0.52 + i * 0.11);
      canvas.drawRect(
        Rect.fromLTWH(0, y, w, h * 0.022),
        Paint()..color = Colors.white.withValues(alpha: 0.055),
      );
    }
  }

  /// The town at night: a skyline of roofs behind the pipes.
  void _townSkyline(Canvas canvas, double w, double h) {
    final env = game.theme;
    final baseY = h * 0.82;
    for (var i = 0; i < 10; i++) {
      final r1 = _seed(i * 13 + 3);
      final r2 = _seed(i * 7 + 11);
      final bw = w * (0.06 + r1 * 0.06);
      final bh = h * (0.045 + r2 * 0.085);
      final x = (i / 10) * w - w * 0.02;
      canvas.drawRect(
        Rect.fromLTWH(x, baseY - bh, bw, bh + h * 0.2),
        Paint()..color = env.hillDark.withValues(alpha: 0.55),
      );
      final roof = Path()
        ..moveTo(x - w * 0.004, baseY - bh)
        ..lineTo(x + bw / 2, baseY - bh - h * 0.018)
        ..lineTo(x + bw + w * 0.004, baseY - bh)
        ..close();
      canvas.drawPath(roof, Paint()..color = env.hillDark.withValues(alpha: 0.55));
      if (r1 > 0.45) {
        canvas.drawRect(
          Rect.fromLTWH(x + bw * 0.35, baseY - bh * 0.6, bw * 0.16, bh * 0.18),
          Paint()..color = env.accent.withValues(alpha: 0.55),
        );
      }
    }
  }

  /// A volcano on the horizon with its crater lit from inside.
  void _volcanoGlow(Canvas canvas, double w, double h) {
    final env = game.theme;
    final baseY = h * 0.80;
    final peak = Offset(w * 0.68, h * 0.40);
    final cone = Path()
      ..moveTo(w * 0.44, baseY)
      ..lineTo(peak.dx - w * 0.03, peak.dy)
      ..lineTo(peak.dx + w * 0.03, peak.dy)
      ..lineTo(w * 0.92, baseY)
      ..close();
    canvas.drawPath(cone, Paint()..color = env.hillDark.withValues(alpha: 0.85));
    canvas.drawCircle(
      peak,
      h * 0.10,
      Paint()
        ..shader = _cached('crater-${h.round()}', () => RadialGradient(
              colors: [env.accent.withValues(alpha: 0.55), env.accent.withValues(alpha: 0)],
              stops: const [0.1, 1],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: h * 0.10))),
    );
    // ember streaks rising out of the crater
    for (var i = 0; i < 5; i++) {
      final t = (game.time * 0.35 + i * 0.21) % 1.0;
      final x = peak.dx + math.sin(i * 2.1 + game.time * 0.7) * w * 0.03;
      final y = peak.dy - t * h * 0.20;
      canvas.drawCircle(
        Offset(x, y),
        h * 0.004 * (1 - t * 0.5),
        Paint()..color = env.accent.withValues(alpha: 0.75 * (1 - t)),
      );
    }
  }

  /// Ribbons of aurora drifting above the ice.
  void _auroraBands(Canvas canvas, double w, double h) {
    final env = game.theme;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * 0.020
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final y0 = h * (0.12 + i * 0.055);
      final path = Path()..moveTo(-w * 0.05, y0);
      for (var k = 0; k <= 6; k++) {
        final x = (k / 6) * w * 1.1 - w * 0.05;
        final y = y0 + math.sin(k * 1.1 + game.time * 0.5 + i) * h * 0.022;
        path.lineTo(x, y);
      }
      paint
        ..color = env.accent.withValues(alpha: 0.16 - i * 0.03)
        ..shader = null;
      canvas.drawPath(path, paint);
    }
  }

  /// The last place: stars, and a slow turning ring behind everything.
  void _starField(Canvas canvas, double w, double h) {
    final env = game.theme;
    for (var i = 0; i < 70; i++) {
      final r1 = _seed(i * 19 + 3);
      final r2 = _seed(i * 29 + 7);
      final twinkle = 0.55 + 0.45 * math.sin(game.time * 1.3 + i).abs();
      canvas.drawCircle(
        Offset(r1 * w, r2 * h * 0.92),
        h * (0.0016 + _seed(i * 5 + 1) * 0.0022),
        Paint()..color = Colors.white.withValues(alpha: 0.35 + 0.5 * twinkle),
      );
    }
    final ring = Offset(w * 0.5, h * 0.30);
    canvas.drawCircle(
      ring,
      h * 0.16,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, h * 0.003)
        ..color = env.accent.withValues(alpha: 0.28),
    );
    canvas.drawCircle(
      ring,
      h * 0.23,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, h * 0.002)
        ..color = env.accent.withValues(alpha: 0.14),
    );
  }

  /// The desert sun: high, pale, with the haze ring around it.
  void _hazySun(Canvas canvas, double w, double h) {
    final sun = Offset(w * 0.30, h * 0.155);
    final r = h * 0.046;
    canvas.drawCircle(
      sun,
      r * 3.4,
      Paint()
        ..shader = _cached('haze-${r.round()}', () => RadialGradient(
              colors: [const Color(0xFFFFE9A8).withValues(alpha: 0.50), const Color(0xFFFFE9A8).withValues(alpha: 0)],
              stops: const [0.30, 1],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 3.4))),
    );
    canvas.drawCircle(sun, r, Paint()..color = const Color(0xFFFFF4C9));
    canvas.drawCircle(
      sun,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, h * 0.003)
        ..color = const Color(0xFFE8892B).withValues(alpha: 0.55),
    );
    // Heat shimmer: a few thin wavering lines low over the dunes.
    for (var i = 0; i < 3; i++) {
      final y = h * (0.56 + i * 0.06);
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= w; x += 12) {
        path.lineTo(x, y + math.sin(x * 0.06 + game.time * 2.4 + i) * h * 0.004);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, h * 0.002)
          ..color = Colors.white.withValues(alpha: 0.09),
      );
    }
  }

  /// A jagged range behind the snow hills, caps picked out in white.
  void _mountainRange(Canvas canvas, double w, double h) {
    final env = game.theme;
    final off = game.scrollPx * 0.012;
    final bucket = off % _propSpan;
    final key = 'range-${w.round()}-${h.round()}-${game.level.id}';
    var pic = _propPics[key];
    if (pic == null) {
      final rec = ui.PictureRecorder();
      final pc = Canvas(rec);
      final baseY = h * 0.62;
      final body = Paint()..color = env.hillDark.withValues(alpha: 0.55);
      final cap = Paint()..color = Colors.white.withValues(alpha: 0.75);
      final span = w * 0.34;
      final n = ((_propSpan + w) / span).ceil() + 2;
      for (var i = 0; i < n; i++) {
        final r1 = _seed(i * 19 + 3 + game.level.id * 5);
        final cx = i * span + r1 * span * 0.4;
        final peak = baseY - h * (0.16 + r1 * 0.12);
        final half = span * (0.42 + r1 * 0.2);
        final path = Path()
          ..moveTo(cx - half, baseY + 4)
          ..lineTo(cx, peak)
          ..lineTo(cx + half, baseY + 4)
          ..close();
        pc.drawPath(path, body);
        final capPath = Path()
          ..moveTo(cx - half * 0.30, peak + (baseY - peak) * 0.26)
          ..lineTo(cx, peak)
          ..lineTo(cx + half * 0.30, peak + (baseY - peak) * 0.26)
          ..lineTo(cx + half * 0.10, peak + (baseY - peak) * 0.34)
          ..lineTo(cx - half * 0.06, peak + (baseY - peak) * 0.22)
          ..close();
        pc.drawPath(capPath, cap);
      }
      pic = rec.endRecording();
      _propPics[key] = pic;
    }
    canvas.save();
    canvas.translate(-bucket, 0);
    canvas.drawPicture(pic);
    canvas.restore();
  }

  /// Underwater: a bright surface band at the top and slow shafts of light.
  void _waterLight(Canvas canvas, double w, double h) {
    final top = Rect.fromLTWH(0, 0, w, h * 0.30);
    canvas.drawRect(
      top,
      Paint()
        ..shader = _cached('surface-${w.round()}-${h.round()}', () => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white.withValues(alpha: 0.42), Colors.white.withValues(alpha: 0)],
            ).createShader(top)),
    );
    for (var i = 0; i < 4; i++) {
      final r1 = _seed(i * 29 + 7);
      final x = w * (0.08 + r1 * 0.9);
      final sway = math.sin(game.time * 0.5 + i * 1.7) * w * 0.03;
      final width = w * (0.028 + r1 * 0.034);
      final path = Path()
        ..moveTo(x + sway, -20)
        ..lineTo(x + sway + width, -20)
        ..lineTo(x + sway + width * 2.2, h * 0.95)
        ..lineTo(x + sway + width * 1.1, h * 0.95)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = _cached('shaft-${w.round()}-${h.round()}', () => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0)],
              ).createShader(Rect.fromLTWH(0, 0, w, h))),
      );
    }
  }

  void _propLayer(Canvas canvas, double w, double h, {required bool far}) {
    final env = game.theme;
    final parallax = far ? 0.045 : 0.12;
    final scale = far ? 0.62 : 1.0;
    final baseY = far
        ? h * 0.742
        : (env.scenery == Scenery.coast ? h * 0.905 : h * 0.855);
    final alpha = far ? 0.55 : 0.95;
    final spacing = far ? 205.0 : 148.0;
    final off = game.scrollPx * parallax;
    final bucket = off % _propSpan;
    final key = 'prop-${env.scenery.name}-$far-${w.round()}-${h.round()}-${game.level.id}';
    var pic = _propPics[key];
    if (pic == null) {
      final rec = ui.PictureRecorder();
      final pc = Canvas(rec);
      final n = ((_propSpan + w) / spacing).ceil() + 3;
      for (var i = 0; i < n; i++) {
        final r1 = _seed(i * 7 + (far ? 31 : 71) + game.level.id * 13);
        final r2 = _seed(i * 11 + (far ? 53 : 97) + game.level.id * 13);
        final x = i * spacing + r1 * spacing * 0.45;
        final s = scale * (0.80 + r2 * 0.45);
        _prop(pc, env, x, baseY - (far ? h * 0.018 * r2 : 0), h, s, alpha);
      }
      pic = rec.endRecording();
      _propPics[key] = pic;
    }
    canvas.save();
    canvas.translate(-bucket, 0);
    canvas.drawPicture(pic);
    canvas.restore();
  }

  /// One prop, drawn standing on (x, baseY).
  void _prop(Canvas pc, Environment env, double x, double baseY, double h, double s, double alpha) {
    final paint = Paint();
    switch (env.scenery) {
      case Scenery.blossom:
        final trunkH = h * 0.075 * s;
        paint.color = env.accentDark.withValues(alpha: alpha);
        pc.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - h * 0.008 * s, baseY - trunkH, h * 0.016 * s, trunkH + 4),
            Radius.circular(h * 0.006),
          ),
          paint,
        );
        final canopyY = baseY - trunkH - h * 0.030 * s;
        final blobs = [
          [0.0, 0.0, 1.0],
          [-0.75, 0.28, 0.72],
          [0.75, 0.24, 0.66],
        ];
        for (final b in blobs) {
          paint.color = env.accent.withValues(alpha: alpha * 0.92);
          pc.drawCircle(
            Offset(x + b[0] * h * 0.030 * s, canopyY + b[1] * h * 0.020 * s),
            h * 0.030 * s * b[2],
            paint,
          );
        }
        paint.color = Colors.white.withValues(alpha: alpha * 0.55);
        pc.drawCircle(Offset(x - h * 0.014 * s, canopyY - h * 0.008 * s), h * 0.011 * s, paint);
      case Scenery.marsh:
        for (var b = 0; b < 5; b++) {
          final r = _seed((x * 3 + b * 17).round());
          final bh = h * (0.05 + r * 0.05) * s;
          final lean = (r - 0.5) * h * 0.02 * s;
          final path = Path()
            ..moveTo(x + (r - 0.5) * h * 0.012 * s, baseY)
            ..quadraticBezierTo(x + lean, baseY - bh * 0.6, x + lean * 1.6, baseY - bh);
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.2, h * 0.0035 * s)
            ..color = env.accentDark.withValues(alpha: alpha);
          pc.drawPath(path, paint);
        }
        paint.style = PaintingStyle.fill;
        paint.color = env.accent.withValues(alpha: alpha * 0.9);
        pc.drawCircle(Offset(x + h * 0.012 * s, baseY - h * 0.075 * s), h * 0.005 * s, paint);
      case Scenery.town:
        final bw = h * 0.10 * s;
        final bh = h * 0.075 * s;
        final rect = Rect.fromLTWH(x - bw / 2, baseY - bh, bw, bh);
        pc.drawRect(rect, Paint()..color = env.hillDark.withValues(alpha: alpha));
        final roof = Path()
          ..moveTo(rect.left - h * 0.008 * s, rect.top)
          ..lineTo(rect.center.dx, rect.top - h * 0.030 * s)
          ..lineTo(rect.right + h * 0.008 * s, rect.top)
          ..close();
        pc.drawPath(roof, Paint()..color = env.hill.withValues(alpha: alpha));
        for (var i = 0; i < 2; i++) {
          pc.drawRect(
            Rect.fromLTWH(rect.left + bw * (0.18 + 0.45 * i), rect.top + bh * 0.35, bw * 0.20, bh * 0.26),
            Paint()..color = env.accent.withValues(alpha: alpha * 0.85),
          );
        }
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, h * 0.0022)
          ..color = env.accentDark.withValues(alpha: alpha);
        pc.drawLine(
          Offset(rect.center.dx, rect.top - h * 0.030 * s),
          Offset(rect.center.dx, rect.top - h * 0.055 * s),
          paint,
        );
        paint.style = PaintingStyle.fill;
        pc.drawCircle(Offset(rect.center.dx, rect.top - h * 0.062 * s), h * 0.009 * s, Paint()..color = env.accent.withValues(alpha: alpha));
      case Scenery.falls:
        // broad leaves on a leaning stem, with a drip
        final stemH = h * 0.06 * s;
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.4, h * 0.0035 * s)
          ..color = env.accentDark.withValues(alpha: alpha);
        pc.drawLine(Offset(x, baseY), Offset(x + h * 0.012 * s, baseY - stemH), paint);
        paint.style = PaintingStyle.fill;
        for (var i = 0; i < 3; i++) {
          final ly = baseY - stemH * (0.45 + 0.28 * i);
          final dir = i.isEven ? 1.0 : -1.0;
          pc.drawOval(
            Rect.fromCenter(
              center: Offset(x + h * 0.012 * s + dir * h * 0.026 * s, ly),
              width: h * 0.055 * s,
              height: h * 0.022 * s,
            ),
            Paint()..color = env.accent.withValues(alpha: alpha * 0.85),
          );
        }
        pc.drawCircle(
          Offset(x + h * 0.030 * s, baseY - stemH * 0.35),
          h * 0.004 * s,
          Paint()..color = Colors.white.withValues(alpha: alpha * 0.6),
        );
      case Scenery.mesa:
        final sh = h * 0.075 * s;
        final w2 = h * 0.030 * s;
        pc.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - w2, baseY - sh, w2 * 2, sh),
            Radius.circular(h * 0.006 * s),
          ),
          Paint()..color = env.hillDark.withValues(alpha: alpha),
        );
        pc.drawRect(
          Rect.fromLTWH(x - w2 * 0.55, baseY - sh - h * 0.02 * s, w2 * 1.1, h * 0.02 * s),
          Paint()..color = env.hill.withValues(alpha: alpha),
        );
      case Scenery.storm:
        // a bent tree taking the wind
        final th = h * 0.085 * s;
        final path = Path()
          ..moveTo(x, baseY)
          ..quadraticBezierTo(x + h * 0.026 * s, baseY - th * 0.6, x + h * 0.040 * s, baseY - th);
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.6, h * 0.004 * s)
          ..color = env.accentDark.withValues(alpha: alpha);
        pc.drawPath(path, paint);
        paint.style = PaintingStyle.fill;
        pc.drawOval(
          Rect.fromCenter(
            center: Offset(x + h * 0.050 * s, baseY - th * 0.92),
            width: h * 0.055 * s,
            height: h * 0.030 * s,
          ),
          Paint()..color = env.accentDark.withValues(alpha: alpha * 0.9),
        );
      case Scenery.cave:
        final ch = h * 0.055 * s;
        for (var i = 0; i < 3; i++) {
          final r = _seed((x * 5 + i * 23).round());
          final cx = x + (i - 1) * h * 0.018 * s;
          final hh = ch * (0.6 + r * 0.8);
          final shard = Path()
            ..moveTo(cx - h * 0.010 * s, baseY)
            ..lineTo(cx, baseY - hh)
            ..lineTo(cx + h * 0.010 * s, baseY)
            ..close();
          pc.drawPath(shard, Paint()..color = env.accent.withValues(alpha: alpha * 0.75));
        }
      case Scenery.clouds:
        final cw = h * 0.075 * s;
        for (var i = 0; i < 3; i++) {
          pc.drawCircle(
            Offset(x + (i - 1) * cw * 0.32, baseY - cw * (i == 1 ? 0.42 : 0.28)),
            cw * (i == 1 ? 0.34 : 0.26),
            Paint()..color = Colors.white.withValues(alpha: alpha * 0.92),
          );
        }
        pc.drawCircle(
          Offset(x, baseY - cw * 0.30),
          cw * 0.30,
          Paint()..color = env.hillDark.withValues(alpha: alpha * 0.25),
        );
      case Scenery.cinder:
        final sh = h * 0.10 * s;
        final spire = Path()
          ..moveTo(x - h * 0.030 * s, baseY)
          ..lineTo(x - h * 0.008 * s, baseY - sh)
          ..lineTo(x + h * 0.012 * s, baseY - sh * 0.72)
          ..lineTo(x + h * 0.032 * s, baseY)
          ..close();
        pc.drawPath(spire, Paint()..color = env.hillDark.withValues(alpha: alpha));
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, h * 0.003 * s)
          ..color = env.accent.withValues(alpha: alpha * 0.8);
        pc.drawLine(Offset(x - h * 0.004 * s, baseY - sh * 0.55), Offset(x + h * 0.008 * s, baseY - sh * 0.1), paint);
        paint.style = PaintingStyle.fill;
      case Scenery.coast:
        final trunkH = h * 0.095 * s;
        final path = Path()
          ..moveTo(x, baseY)
          ..quadraticBezierTo(x + h * 0.018 * s, baseY - trunkH * 0.6, x + h * 0.008 * s, baseY - trunkH);
        paint
          ..color = env.accentDark.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = h * 0.009 * s
          ..strokeCap = StrokeCap.round;
        pc.drawPath(path, paint);
        paint.style = PaintingStyle.fill;
        final top = Offset(x + h * 0.008 * s, baseY - trunkH);
        for (var f = 0; f < 5; f++) {
          final a = -math.pi / 2 + (f - 2) * 0.62;
          paint.color = env.accent.withValues(alpha: alpha);
          pc.drawOval(
            Rect.fromCenter(
              center: top + Offset(math.cos(a) * h * 0.026 * s, math.sin(a) * h * 0.026 * s),
              width: h * 0.052 * s,
              height: h * 0.016 * s,
            ),
            paint,
          );
        }
        pc.drawCircle(top, h * 0.008 * s, Paint()..color = env.accentDark.withValues(alpha: alpha));
      case Scenery.grove:
        final trunkH = h * 0.082 * s;
        paint.color = env.accentDark.withValues(alpha: alpha);
        pc.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - h * 0.009 * s, baseY - trunkH, h * 0.018 * s, trunkH + 4),
            Radius.circular(h * 0.006),
          ),
          paint,
        );
        final canopyY = baseY - trunkH - h * 0.026 * s;
        paint.color = env.accent.withValues(alpha: alpha * 0.95);
        pc.drawCircle(Offset(x, canopyY), h * 0.042 * s, paint);
        paint.color = const Color(0xFFF0A33C).withValues(alpha: alpha * 0.85);
        pc.drawCircle(Offset(x - h * 0.026 * s, canopyY + h * 0.012 * s), h * 0.026 * s, paint);
        pc.drawCircle(Offset(x + h * 0.028 * s, canopyY + h * 0.010 * s), h * 0.024 * s, paint);
      case Scenery.peaks:
        paint.color = env.accent.withValues(alpha: alpha);
        for (var t = 0; t < 3; t++) {
          final ty = baseY - h * 0.028 * s * t;
          final tw = h * 0.030 * s * (1 - t * 0.22);
          final path = Path()
            ..moveTo(x - tw, ty)
            ..lineTo(x, ty - h * 0.055 * s)
            ..lineTo(x + tw, ty)
            ..close();
          pc.drawPath(path, paint);
        }
        paint.color = Colors.white.withValues(alpha: alpha * 0.8);
        final tip = Path()
          ..moveTo(x - h * 0.014 * s, baseY - h * 0.111 * s + h * 0.014 * s)
          ..lineTo(x, baseY - h * 0.111 * s)
          ..lineTo(x + h * 0.014 * s, baseY - h * 0.111 * s + h * 0.014 * s)
          ..close();
        pc.drawPath(tip, paint);
      case Scenery.dunes:
        // A cactus, and a rock beside it.
        paint.color = env.accent.withValues(alpha: alpha);
        final ch = h * 0.070 * s;
        final cw = h * 0.014 * s;
        pc.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - cw / 2, baseY - ch, cw, ch + 4),
            Radius.circular(cw / 2),
          ),
          paint,
        );
        pc.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - cw * 2.0, baseY - ch * 0.78, cw, ch * 0.46),
            Radius.circular(cw / 2),
          ),
          paint,
        );
        pc.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x + cw * 1.0, baseY - ch * 0.62, cw, ch * 0.40),
            Radius.circular(cw / 2),
          ),
          paint,
        );
        paint.color = env.accentDark.withValues(alpha: alpha * 0.7);
        pc.drawOval(
          Rect.fromCenter(center: Offset(x + h * 0.048 * s, baseY - h * 0.008 * s), width: h * 0.036 * s, height: h * 0.016 * s),
          paint,
        );
      case Scenery.reef:
        // A coral fan: a trunk that splits into arms.
        paint
          ..color = env.accent.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = h * 0.008 * s
          ..strokeCap = StrokeCap.round;
        final ch = h * 0.115 * s;
        final sway = math.sin(game.time * 0.8 + x * 0.01) * h * 0.004;
        for (var a = 0; a < 4; a++) {
          final lean = (a - 1.5) * 0.45;
          final path = Path()
            ..moveTo(x, baseY)
            ..quadraticBezierTo(
              x + lean * h * 0.02 * s,
              baseY - ch * 0.6,
              x + lean * h * 0.035 * s + sway,
              baseY - ch,
            );
          pc.drawPath(path, paint);
        }
        paint.style = PaintingStyle.fill;
        paint.color = const Color(0xFFF9A8D4).withValues(alpha: alpha * 0.85);
        for (var a = 0; a < 4; a++) {
          pc.drawCircle(
            Offset(x + (a - 1.5) * h * 0.024 * s + sway, baseY - ch),
            h * 0.008 * s,
            paint,
          );
        }
      default:
        break;
    }
  }

  /// A few fish crossing the reef, in silhouette so they read as distance.
  void _fish(Canvas canvas, double w, double h) {
    for (var i = 0; i < 3; i++) {
      final speed = w * (0.035 + 0.02 * i);
      final x = ((game.time * speed + i * w * 0.45) % (w + 160)) - 80;
      final y = h * (0.28 + 0.19 * i) + math.sin(game.time * 0.9 + i * 2.1) * h * 0.018;
      final len = h * (0.046 + 0.012 * i);
      final paint = Paint()..color = const Color(0xFFBFF5FF).withValues(alpha: 0.34);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: len, height: len * 0.45),
        paint,
      );
      final tail = Path()
        ..moveTo(x - len * 0.48, y)
        ..lineTo(x - len * 0.80, y - len * 0.24)
        ..lineTo(x - len * 0.80, y + len * 0.24)
        ..close();
      canvas.drawPath(tail, paint);
      final fin = Path()
        ..moveTo(x - len * 0.10, y - len * 0.22)
        ..lineTo(x + len * 0.16, y - len * 0.40)
        ..lineTo(x + len * 0.22, y - len * 0.20)
        ..close();
      canvas.drawPath(fin, paint);
    }
  }

  /// What drifts through the air here. Kept light: two dozen marks a frame.
  void _ambient(Canvas canvas, double w, double h) {
    final env = game.theme;
    final t = game.time;
    final paint = Paint();
    final int count;
    switch (env.scenery) {
      case Scenery.coast:
        return;
      case Scenery.reef:
        count = 16;
      default:
        count = 22;
    }
    for (var i = 0; i < count; i++) {
      final r1 = _seed(i * 3 + 11);
      final r2 = _seed(i * 5 + 23);
      final r3 = _seed(i * 9 + 37);
      switch (env.scenery) {
        case Scenery.blossom:
          final y = ((r2 * h + t * h * 0.05 * (0.7 + r3)) % (h + 40)) - 20;
          final x = ((r1 * w + t * w * 0.045 + math.sin(t * 0.9 + r3 * 6) * w * 0.02) % (w + 40)) - 20;
          paint.color = env.accent.withValues(alpha: 0.6);
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(t * 1.1 + r3 * 6);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: h * 0.013, height: h * 0.007),
            paint,
          );
          canvas.restore();
        case Scenery.grove:
          final y = ((r2 * h + t * h * 0.10 * (0.7 + r3)) % (h + 40)) - 20;
          final x = ((r1 * w - t * w * 0.06 + math.sin(t * 1.4 + r3 * 5) * w * 0.03) % (w + 40));
          paint.color = (i.isEven ? env.accent : const Color(0xFFF0A33C)).withValues(alpha: 0.7);
          canvas.save();
          canvas.translate(x + 20, y);
          canvas.rotate(t * 2.2 + r3 * 6);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: h * 0.016, height: h * 0.009),
              Radius.circular(h * 0.004),
            ),
            paint,
          );
          canvas.restore();
        case Scenery.peaks:
          final y = ((r2 * h + t * h * 0.055 * (0.6 + r3)) % (h + 30)) - 15;
          final x = ((r1 * w + math.sin(t * 0.7 + r3 * 7) * w * 0.018) % (w + 30)) - 15;
          paint.color = Colors.white.withValues(alpha: 0.55 + 0.3 * r3);
          canvas.drawCircle(Offset(x, y), h * (0.0025 + r1 * 0.0035), paint);
        case Scenery.dunes:
          final y = h * (0.45 + r2 * 0.5);
          final x = ((r1 * w + t * w * 0.10 * (0.6 + r3)) % (w + 60)) - 30;
          paint.color = Colors.white.withValues(alpha: 0.10 + 0.10 * r3);
          canvas.drawRect(
            Rect.fromLTWH(x, y, w * (0.05 + r1 * 0.07), math.max(1.0, h * 0.0022)),
            paint,
          );
        case Scenery.reef:
          final y = h - (((r2 * h) + t * h * 0.06 * (0.5 + r3)) % (h + 30));
          final x = r1 * w + math.sin(t * 1.6 + r3 * 6) * w * 0.012;
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, h * 0.0022)
            ..color = Colors.white.withValues(alpha: 0.45);
          canvas.drawCircle(Offset(x, y), h * (0.004 + r2 * 0.006), paint);
          paint.style = PaintingStyle.fill;
        case Scenery.coast:
          break;
        default:
          break;
      }
    }
    if (env.scenery == Scenery.reef) _fish(canvas, w, h);
  }

  /// The checkered gate that ends a level: it scrolls in once the last pipe is
  /// behind the bird, so finishing is something the bird flies through.
  void _finishGate(Canvas canvas, double w, double h) {
    // Only once the run is actually finishing: the sentinel sits far off
    // screen, and the gate stays up through the celebration behind the bird.
    if (!game.finishing && game.phase != GamePhase.cleared) return;
    final x = game.finishX;
    if (x < -w * 0.2 || x > w * 1.2) return;
    final cell = h * 0.024;
    final paint = Paint();
    for (double y = 0; y < h; y += cell) {
      final row = (y / cell).round();
      for (var c = 0; c < 2; c++) {
        paint.color = (row + c) % 2 == 0
            ? Colors.white.withValues(alpha: 0.95)
            : const Color(0xFF1F2937).withValues(alpha: 0.92);
        canvas.drawRect(Rect.fromLTWH(x + c * cell, y, cell, cell), paint);
      }
    }
    // A pole caps the gate at the top and the bottom.
    final pole = Paint()..color = const Color(0xFF1F2937);
    canvas.drawRect(Rect.fromLTWH(x - h * 0.006, 0, cell * 2 + h * 0.012, h * 0.026), pole);
    canvas.drawRect(Rect.fromLTWH(x - h * 0.006, h - h * 0.026, cell * 2 + h * 0.012, h * 0.026), pole);
  }

  void _hills(Canvas canvas, double w, double h) {
    final theme = game.theme;
    final scroll = game.scrollPx;
    if (theme.scenery == Scenery.coast) {
      _sea(canvas, w, h);
      return;
    }
    if (theme.scenery == Scenery.reef) {
      _seafloor(canvas, w, h);
      return;
    }
    final strong = theme.scenery == Scenery.peaks;
    // Far to near. A nearer layer takes more of the world's scroll, so the
    // depth reads as depth instead of one flat sheet moving past.
    _hillLayer(canvas, w, h, theme.hillDark, h * 0.63, h * 0.075, scroll * 0.02, 0.70, strong ? 0.40 : 0.28);
    _hillLayer(canvas, w, h, theme.hillDark, h * 0.72, h * 0.055, scroll * 0.05, 1.00, strong ? 0.62 : 0.55);
    _hillLayer(canvas, w, h, theme.hill, h * 0.82, h * 0.045, scroll * 0.10, 1.35, 0.92);
  }

  /// Flat water with a horizon, wave lines, and the sand the palms stand on.
  void _sea(Canvas canvas, double w, double h) {
    final env = game.theme;
    final top = h * 0.545;
    final sandTop = h * 0.885;
    final rect = Rect.fromLTRB(0, top, w, sandTop);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = _cached('sea-${w.round()}-${h.round()}-${env.hill.toARGB32()}-${env.hillDark.toARGB32()}', () =>
            LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [env.hill, env.hillDark],
            ).createShader(rect)),
    );
    // The horizon catches the light.
    canvas.drawRect(
      Rect.fromLTWH(0, top, w, math.max(1.5, h * 0.003)),
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );
    // Wave lines that slide sideways, so the water is moving, not a blue wall.
    for (var i = 0; i < 9; i++) {
      final r1 = _seed(i * 13 + 3);
      final y = top + (sandTop - top) * (0.10 + r1 * 0.82);
      final speed = 0.6 + r1;
      final x = ((r1 * w * 2 + game.time * w * 0.035 * speed) % (w + 80)) - 40;
      final len = w * (0.05 + r1 * 0.09);
      canvas.drawRect(
        Rect.fromLTWH(x, y, len, math.max(1.0, h * 0.0028)),
        Paint()..color = Colors.white.withValues(alpha: 0.22 + 0.12 * r1),
      );
    }
    // Wet sand, then the dry sand band.
    canvas.drawRect(
      Rect.fromLTRB(0, sandTop, w, h),
      Paint()..color = env.ground,
    );
    canvas.drawRect(
      Rect.fromLTRB(0, sandTop, w, sandTop + h * 0.012),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
    for (var i = 0; i < 10; i++) {
      final r1 = _seed(i * 31 + 11);
      final x = (r1 * w + game.scrollPx * 0.2) % w;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, sandTop + h * 0.02 + r1 * h * 0.02),
          width: h * 0.012,
          height: h * 0.005,
        ),
        Paint()..color = const Color(0xFFB08A4E).withValues(alpha: 0.35),
      );
    }
  }

  /// Underwater floor: soft ridges with the light landing on them.
  void _seafloor(Canvas canvas, double w, double h) {
    final env = game.theme;
    final scroll = game.scrollPx;
    _hillLayer(canvas, w, h, env.hillDark, h * 0.78, h * 0.07, scroll * 0.03, 0.75, 0.85);
    _hillLayer(canvas, w, h, env.hill, h * 0.86, h * 0.05, scroll * 0.07, 1.15, 0.95);
    // Seaweed in the foreground, swaying with the current.
    for (var i = 0; i < 11; i++) {
      final r1 = _seed(i * 41 + 7);
      final x = ((r1 * w * 1.6 - scroll * 0.16) % (w + 60)) - 30;
      final baseY = h * (0.93 + r1 * 0.03);
      final tall = h * (0.07 + r1 * 0.07);
      final sway = math.sin(game.time * 1.3 + i) * w * 0.02;
      final path = Path()
        ..moveTo(x, baseY)
        ..quadraticBezierTo(x + sway * 0.6, baseY - tall * 0.55, x + sway, baseY - tall);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2.0, h * 0.007)
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF3FBF8B).withValues(alpha: 0.70),
      );
    }
  }

  // Hills are rebuilt from ~75 sine points per layer, per frame. Recording
  // each layer into a picture and reusing it while the scroll offset stays
  // inside a 2px bucket turns that into one drawPicture call for most frames.
  // Same picture, same pixels, far less work per frame - which is what costs
  // frames on the web build.
  static final Map<String, ui.Picture> _hillPics = {};

  /// How far a hill layer can slide before its picture wraps. One level moves
  /// a layer by a few hundred pixels, so this is never reached in a level; the
  /// picture is recorded once and slid, instead of being recorded again for
  /// every two pixels of scroll.
  static const double _hillSpan = 5000;

  /// The same idea for the prop layers and the mountain range: record the
  /// whole strip once and slide it, instead of recording a fresh picture every
  /// two pixels of scroll and throwing the set away at ninety entries.
  static const double _propSpan = 2000;

  void _hillLayer(Canvas canvas, double w, double h, Color color, double baseY, double amp, double offsetPx, double freq, double alpha) {
    final bucket = ((offsetPx % _hillSpan) / 2).round() * 2.0;
    final key = '${color.toARGB32()}-${baseY.round()}-${amp.round()}-$freq-$alpha-'
        '${w.round()}-${h.round()}';
    var pic = _hillPics[key];
    if (pic == null) {
      final rec = ui.PictureRecorder();
      final pc = Canvas(rec);
      final path = Path()..moveTo(-20, h + 20);
      for (var x = -20.0; x <= w + _hillSpan + 20; x += 6) {
        final y = baseY +
            math.sin(x * 0.010 * freq) * amp +
            math.sin(x * 0.027 * freq) * amp * 0.45;
        path.lineTo(x, y);
      }
      path
        ..lineTo(w + _hillSpan + 20, h + 20)
        ..close();
      pc.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
      pic = rec.endRecording();
      _hillPics[key] = pic;
    }
    canvas.save();
    canvas.translate(-bucket, 0);
    canvas.drawPicture(pic);
    canvas.restore();
  }


  /// The end of the tour. A giant gold egg comes up over the last place, the
  /// whole tour's promise, and it cracks: light through the seams first, then
  /// it opens and the bird goes inside.
  void _finale(Canvas canvas, double w, double h) {
    final t = game.finaleT;
    final rise = Curves.easeOutCubic.transform((t / 1.1).clamp(0.0, 1.0));
    final c = Offset(w * 0.5, h * (1.22 - 0.58 * rise));
    final eh = h * (0.20 + 0.25 * rise);
    final ew = eh * 0.76;
    // The light the egg throws, behind it.
    canvas.drawCircle(
      c,
      eh * 1.5,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE9A3).withValues(alpha: 0.42),
            const Color(0xFFFFE9A3).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: eh * 1.5)),
    );
    // Wedges of light, longer at the sides, pushing out of the frame.
    final split = ((t - 1.5) / 0.7).clamp(0.0, 1.0);
    final crack = ((t - 0.9) / 0.5).clamp(0.0, 1.0);
    if (split <= 0) {
      canvas.drawPath(_eggPath(c, ew, eh), Paint()..shader = _eggShader(c, ew, eh));
      // The shell seam, and the light coming through it.
      if (crack > 0) {
        final seam = _eggCrack(c, ew, eh);
        canvas.save();
        canvas.clipPath(_eggPath(c, ew, eh));
        // Light inside the shell, pushing out through the crack.
        canvas.drawPath(
          seam,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = ew * 0.30
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14)
            ..color = const Color(0xFFFFF3C4).withValues(alpha: 0.95 * crack),
        );
        canvas.drawCircle(
          c,
          eh * 0.26 * crack,
          Paint()
            ..shader = RadialGradient(
              colors: [
                Colors.white.withValues(alpha: 0.85 * crack),
                const Color(0x00FFFFFF),
              ],
            ).createShader(Rect.fromCircle(center: c, radius: eh * 0.26 * crack)),
        );
        // The hot edge of the crack itself, thin.
        canvas.drawPath(
          seam,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, ew * 0.010)
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: crack),
        );
        canvas.restore();
      }
    } else {
      // It opens: two halves swing apart and the light comes out.
      final gap = ew * 1.05 * split;
      for (final dir in [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(c.dx + dir * gap, c.dy + eh * 0.10 * split);
        canvas.rotate(dir * 0.44 * split);
        canvas.scale(0.6 + 0.4 * (1 - split));
        final half = Path.combine(
          PathOperation.intersect,
          _eggPath(const Offset(0, 0), ew, eh),
          Path()..addRect(Rect.fromLTWH(dir < 0 ? -ew : 0, -eh, ew, eh * 2)),
        );
        canvas.drawPath(half, Paint()..shader = _eggShader(const Offset(0, 0), ew, eh));
        canvas.restore();
      }
      final beam = eh * (0.30 + 1.05 * split);
      canvas.drawCircle(
        c,
        beam,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.98),
              const Color(0xFFFFF8DC).withValues(alpha: 0.85 * split),
              const Color(0xFFFFD980).withValues(alpha: 0.45 * split),
              const Color(0x00FFD980),
            ],
            stops: const [0.0, 0.30, 0.62, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: beam)),
      );
    }
    // The whole place fills with the egg's light.
    final wash = ((t - 0.6) / 1.2).clamp(0.0, 1.0);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            const Color(0xFFFFE9A3).withValues(alpha: 0.34 * wash),
            const Color(0x00FFE9A3),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  Path _eggPath(Offset c, double w, double h) {
    final hw = w / 2, hh = h / 2;
    return Path()
      ..moveTo(c.dx, c.dy - hh)
      ..cubicTo(c.dx + hw * 0.60, c.dy - hh * 0.80, c.dx + hw, c.dy - hh * 0.20, c.dx + hw, c.dy + hh * 0.30)
      ..cubicTo(c.dx + hw, c.dy + hh * 0.78, c.dx + hw * 0.58, c.dy + hh, c.dx, c.dy + hh)
      ..cubicTo(c.dx - hw * 0.58, c.dy + hh, c.dx - hw, c.dy + hh * 0.78, c.dx - hw, c.dy + hh * 0.30)
      ..cubicTo(c.dx - hw, c.dy - hh * 0.20, c.dx - hw * 0.60, c.dy - hh * 0.80, c.dx, c.dy - hh)
      ..close();
  }

  Shader _eggShader(Offset c, double w, double h) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: const [Color(0xFFFFF8DC), Color(0xFFFFD54F), Color(0xFFF59E0B)],
      ).createShader(Rect.fromCenter(center: c, width: w * 1.4, height: h * 1.2));

  /// The seam the shell cracks along: a jagged line down the middle.
  Path _eggCrack(Offset c, double w, double h) {
    final p = Path();
    final hh = h / 2, hw = w / 2;
    p.moveTo(c.dx - hw * 0.15, c.dy - hh * 0.85);
    for (var i = 0; i < 7; i++) {
      final f = (i + 1) / 7;
      final x = c.dx + (i.isEven ? -1 : 1) * hw * (0.30 + 0.18 * (i % 3));
      final y = c.dy - hh * 0.85 + hh * 1.7 * f;
      p.lineTo(x, y);
    }
    return p;
  }

  /// The egg that rises out of the break on every clear, a short echo of the
  /// one that ends the tour.
  void _miniEgg(Canvas canvas, double w, double h) {
    final t = game.miniT;
    if (t > 1.55) return;
    // The engine owns where the egg is, because the bird flies at it.
    final c = game.miniEggCentre;
    final eh = game.miniEggH;
    final ew = eh / 1.30;
    // Swallowed: the bird lands at 1.05s. The shell takes the hit (a short
    // squash), a ring of light goes off where it went in, and the seam closes
    // over it. Read as three quick beats at phone size.
    final hit = ((t - 1.05) / 0.22).clamp(0.0, 1.0);
    final squash = t > 1.0 && t < 1.35 ? math.sin(((t - 1.0) / 0.35) * math.pi) : 0.0;
    if (hit > 0 && hit < 1) {
      // A thin ring running out from the shell, not a disc: at phone size a
      // filled circle just greys out the egg it is supposed to light up.
      canvas.drawCircle(
        c,
        eh * (0.45 + 0.55 * hit),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2.0, eh * 0.03 * (1 - hit))
          ..blendMode = BlendMode.plus
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.85 * (1 - hit)),
      );
      canvas.drawCircle(
        c,
        eh * 0.30,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = const Color(0xFFFFF4C2).withValues(alpha: 0.35 * (1 - hit)),
      );
    }
    final wash = Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [
        const Color(0x88FFF4C2),
        const Color(0x33FBBF24),
        const Color(0x00FBBF24),
      ], stops: const [0.0, 0.45, 1.0])
          .createShader(Rect.fromCircle(center: c, radius: eh * 2.6));
    canvas.drawCircle(c, eh * 2.6, wash);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(1 + squash * 0.10, 1 - squash * 0.16);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawPath(_eggPath(c, ew, eh), Paint()..shader = _eggShader(c, ew, eh));
    // Light in the shell, so the egg reads as lit from inside rather than as
    // a flat shape on a dark sky.
    canvas.drawPath(
      _eggPath(c, ew, eh),
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [
          const Color(0x88FFFFFF),
          const Color(0x33FFE9A3),
          const Color(0x00FFFFFF),
        ], stops: const [0.0, 0.5, 1.0])
            .createShader(Rect.fromCircle(center: c, radius: ew * 1.2)),
    );
    canvas.restore();
    // The seam closing over the bird: a line that pulls in from both sides of
    // the shell and is gone by the time the card arrives.
    if (t > 1.05) {
      final close = ((t - 1.05) / 0.35).clamp(0.0, 1.0);
      final half = ew * 0.86 * (1 - close);
      if (half > 0.5) {
        canvas.drawLine(
          Offset(c.dx - half, c.dy),
          Offset(c.dx + half, c.dy),
          Paint()
            ..color = const Color(0xFF8A5A08).withValues(alpha: 0.55 * (1 - close))
            ..strokeWidth = math.max(1.5, eh * 0.012)
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  void _pipes(Canvas canvas, double w, double h) {
    final theme = game.theme;
    for (final pipe in game.pipes) {
      _pipeBody(canvas, pipe.x, -1000, game.pipeW, pipe.top + 1000, theme.pipe, theme.pipeDark, theme.pipeLight, h, top: true);
      _pipeBody(canvas, pipe.x, pipe.top + pipe.gap, game.pipeW, h - (pipe.top + pipe.gap), theme.pipe, theme.pipeDark, theme.pipeLight, h, top: false);
      if (Perf.eggs && pipe.hasEgg && !pipe.eggTaken) {
        final ey = pipe.eggY + math.sin(game.time * 2 + pipe.eggBob) * h * 0.008;
        _egg(canvas, pipe.x + game.pipeW / 2, ey, h * 0.021);
      }
    }
  }

  // A pipe's shading is a purely horizontal gradient, so the shader only
  // depends on the rect's width. Building it for a rect at the origin and
  // translating the canvas lets one shader serve every pipe of that width for
  // the whole run, instead of two new shaders per pipe per frame.
  Shader _pipeShader(double width, Color base, Color dark, Color light) {
    final key = 'pipe-${width.round()}-${base.toARGB32()}-${dark.toARGB32()}-${light.toARGB32()}';
    return _cached(key, () => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [dark, base, light, dark],
          stops: const [0, 0.35, 0.75, 1],
        ).createShader(Rect.fromLTWH(0, 0, width, 1)));
  }

  static final Paint _pipeEdge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = Colors.black.withValues(alpha: 0.25);

  void _pipeBody(Canvas canvas, double x, double y, double pw, double ph, Color base, Color dark, Color light, double h, {required bool top}) {
    if (ph <= 0) return;
    final bodyShader = _pipeShader(pw, base, dark, light);
    canvas.save();
    canvas.translate(x, y);
    canvas.drawRect(Rect.fromLTWH(0, 0, pw, ph), Paint()..shader = bodyShader);
    canvas.drawRect(Rect.fromLTWH(0, 0, pw, ph), _pipeEdge);
    canvas.restore();

    // The cap sits at the gap end of the pipe.
    final capH = math.min(h * 0.035, 26.0);
    final capY = top ? (y + ph - capH) : y;
    final capW = pw * 1.16;
    final capShader = _pipeShader(capW, base, dark, light);
    canvas.save();
    canvas.translate(x - pw * 0.08, capY);
    canvas.drawRect(Rect.fromLTWH(0, 0, capW, capH), Paint()..shader = capShader);
    canvas.drawRect(Rect.fromLTWH(0, 0, capW, capH), _pipeEdge);
    canvas.restore();
  }

  void _egg(Canvas canvas, double x, double y, double r) {
    final glowRect = Rect.fromCenter(center: Offset(x, y), width: r * 2.4, height: r * 2.9);
    canvas.drawOval(
      glowRect,
      Paint()
        ..shader = _cached('egg-glow-${r.round()}', () => RadialGradient(
              colors: [
                const Color(0xFFFDE047).withValues(alpha: 0.55),
                const Color(0xFFFDE047).withValues(alpha: 0.0),
              ],
              stops: const [0.45, 1],
            ).createShader(glowRect)),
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

  static final Map<String, ui.Picture> _groundPics = {};

  /// Bitmaps made from recorded scenery, for ?opt2=1. A Picture replay still
  /// walks every operation it recorded; a bitmap is one textured quad.
  static final Map<String, ui.Image> _bandImgs = {};

  static double get _dpr =>
      ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1.0;

  /// Record [draw] once at device resolution and keep it as an image, then
  /// blit it into [dst]. Only used behind ?opt2=1.
  void _blitBand(Canvas canvas, String key, Rect dst, void Function(Canvas) draw) {
    var img = _bandImgs[key];
    if (img == null) {
      if (_bandImgs.length > 40) _bandImgs.clear();
      final dpr = _dpr;
      final rec = ui.PictureRecorder();
      final pc = Canvas(rec);
      pc.scale(dpr);
      pc.translate(-dst.left, -dst.top);
      draw(pc);
      img = rec
          .endRecording()
          .toImageSync((dst.width * dpr).round(), (dst.height * dpr).round());
      _bandImgs[key] = img;
    }
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  void _ground(Canvas canvas, double w, double h) {
    if (!Perf.opt2) return _groundDraw(canvas, w, h);
    final groundH = h * 0.055;
    final offset = (game.scrollPx % 24).round();
    _blitBand(
      canvas,
      'gnd-${game.level.id}-$offset-${w.round()}-${h.round()}',
      Rect.fromLTWH(0, h - groundH, w, groundH),
      (c) => _groundDraw(c, w, h),
    );
  }

  void _groundDraw(Canvas canvas, double w, double h) {
    final theme = game.theme;
    final groundH = h * 0.055;
    canvas.drawRect(Rect.fromLTWH(0, h - groundH, w, groundH), Paint()..color = theme.ground);
    // The horizon needs a line the eye can find. A pale ground gets a dark lip
    // and a dark ground gets a pale one, so the ground never melts into the
    // sky behind it whatever the place's palette does.
    canvas.drawRect(
      Rect.fromLTWH(0, h - groundH, w, math.max(1.5, h * 0.0032)),
      Paint()
        ..color = (theme.ground.computeLuminance() > theme.skyBottom.computeLuminance()
                ? const Color(0xFF000000)
                : Colors.white)
            .withValues(alpha: 0.28),
    );
    // The stripe band only has 24 distinct positions; record it once per
    // position instead of drawing ~20 rects every frame.
    if (theme.scenery == Scenery.coast ||
        theme.scenery == Scenery.dunes ||
        theme.scenery == Scenery.reef) {
      // Sand has no stripes: a soft darker lip and a few pebbles instead.
      canvas.drawRect(
        Rect.fromLTWH(0, h - groundH, w, math.max(1.0, h * 0.004)),
        Paint()..color = Colors.white.withValues(alpha: 0.25),
      );
      final pebble = Paint()..color = const Color(0xFF000000).withValues(alpha: 0.10);
      for (var i = 0; i < 12; i++) {
        final r1 = _seed(i * 37 + 5);
        final x = (r1 * w * 1.7 - game.scrollPx * 0.5) % (w + 30) - 15;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x, h - groundH * (0.3 + r1 * 0.5)),
            width: h * 0.014,
            height: h * 0.006,
          ),
          pebble,
        );
      }
      return;
    }
    if (theme.scenery == Scenery.blossom || theme.scenery == Scenery.grove) {
      final dot = Paint()
        ..color = (theme.scenery == Scenery.blossom ? Colors.white : theme.accent)
            .withValues(alpha: theme.scenery == Scenery.blossom ? 0.55 : 0.35);
      for (var i = 0; i < 14; i++) {
        final r1 = _seed(i * 47 + 9);
        final x = (r1 * w * 1.6 - game.scrollPx * 0.45) % (w + 30) - 15;
        canvas.drawCircle(
          Offset(x, h - groundH * (0.25 + r1 * 0.55)),
          math.max(1.0, h * 0.004),
          dot,
        );
      }
    }
    // The stripes repeat every 24 px, so one picture of them is enough: the
    // scroll slides it instead of asking for a new picture per offset.
    final offset = (game.scrollPx % 24).roundToDouble();
    final key = '${theme.ground.toARGB32()}-${w.round()}-${h.round()}';
    var pic = _groundPics[key];
    if (pic == null) {
      final rec = ui.PictureRecorder();
      final pc = Canvas(rec);
      final stripe = Paint()..color = Colors.white.withValues(alpha: 0.18);
      for (var x = -24.0; x < w + 48; x += 24) {
        pc.drawRect(Rect.fromLTWH(x, h - groundH, 12, groundH), stripe);
      }
      pic = rec.endRecording();
      _groundPics[key] = pic;
    }
    canvas.save();
    canvas.translate(-offset, 0);
    canvas.drawPicture(pic);
    canvas.restore();
  }

  // static: a new GamePainter is built on every rebuild, so instance fields
  // do not survive from frame to frame.
  static final Paint _particlePaint = Paint();

  void _particles(Canvas canvas) {
    // One Paint for the whole layer instead of one per particle.
    for (final p in game.particles) {
      final alpha = (p.life / p.max).clamp(0.0, 1.0);
      _particlePaint.color = p.color.withValues(alpha: alpha);
      if (p.shard) {
        // A broken piece of pipe: a short rounded segment, tumbling.
        canvas.save();
        canvas.translate(p.x, p.y);
        canvas.rotate(p.angle);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.r * 3.2, height: p.r * 1.5),
            Radius.circular(p.r * 0.35),
          ),
          _particlePaint,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(Offset(p.x, p.y), p.r, _particlePaint);
      }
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
            fontSize: game.height * 0.026 * p.scale,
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

  /// Bird variants, drawn to compare: 0 round chick, 1 sleek flyer,
  /// 2 chunky parrot. One constant, so the winner is a one-line change.
  static const int birdStyle = 1;

  /// Low-poly faceted bird, the direction the user picked from his own
  /// reference images. Flat-shaded triangles, no gradients.
  static const bool lowPolyBird = false;

  /// Sprite bird cut from the user's own art: body plus a wing pair that
  /// pivots on the shoulder, driven by the flap curve.
  static const bool spriteBird = true;

  /// How big the player's bird is drawn in a run, as a fraction of the size
  /// the art was cut at. It was halved on his ask of Dec 15 (the run was
  /// dropping frames on iPhone); on Dec 19 he said it had got too small, and
  /// then that three quarters was still too small, so it is back to the size
  /// the art was cut at, full.
  ///
  /// The hitbox does not follow this (see the hit radius in engine.dart). The
  /// collision circle is the size it has always been, so a bigger drawing is
  /// easier to see and not a harder game.
  static const double birdDrawScale = 1.0;

  /// The size ladder, compressed at the top.
  ///
  /// Every bird is drawn to the same height and the character's own scale is
  /// what separates them, small bird first. At full size the biggest of them
  /// (Gentleman, 1.70) would stand 109 px tall inside the tightest gap in the
  /// game, which is 125 px on a phone: four fifths of the gap covered by a
  /// drawing whose hit circle is a quarter of it. He wants the bird big, not
  /// the game unreadable, so above 1.0 the ladder is squeezed into half its
  /// spread: the order survives, the top of it stops filling the gap. The
  /// default bird (0.78) is below the knee and is drawn at exactly full size.
  static double drawScaleFor(double characterScale) =>
      characterScale <= 1.0 ? characterScale : 1.0 + (characterScale - 1.0) * 0.5;

  /// The ladder's exceptions, one bird at a time, and only in a run.
  ///
  /// The ladder above is one rule for every bird. This is the list of birds the
  /// rule gets wrong. The blue bat's art is a full round body that fills its
  /// whole cell, so at its ladder height it read as bigger than the birds above
  /// it in the sky; he asked for a small step down on that bird alone (Dec 21:
  /// "too big when it is drawn in play"), and every other bird must look
  /// exactly as it did. 0.90 is that step: a tenth smaller, still the size its
  /// place on the ladder earns, and the collision circle does not move.
  static const Map<String, double> _playScaleTweak = {'bird_10': 0.90};

  /// The bird's height in a run: its place on the ladder, with that bird's own
  /// step down if it has one. A bird with no entry is drawn exactly as before.
  static double playScaleFor(String id, double characterScale) =>
      drawScaleFor(characterScale) * (_playScaleTweak[id] ?? 1.0);

  void _tri(Canvas c, Offset a, Offset b, Offset d, Color col) {
    final p = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy)
      ..lineTo(d.dx, d.dy)
      ..close();
    c.drawPath(p, Paint()..color = col);
  }

  static const bool birdSilhouetteTest = false;

  /// The bird's silhouette, traced as one closed outline in units of the bird
  /// radius, facing right. A single outline is what makes it read as a bird at
  /// 40 px: rounded head, short beak, tapered body, small fan tail. The facets
  /// are painted inside it, so the shape never depends on the shading.
  static const List<Offset> _birdOutline = [
    Offset(1.34, -0.44), // beak tip
    Offset(0.94, -0.58), // beak top
    Offset(0.72, -0.78), // brow
    Offset(0.52, -0.80), // crown
    Offset(0.34, -0.68), // back of head
    Offset(0.26, -0.48), // neck
    Offset(-0.30, -0.42), // back
    Offset(-0.60, -0.28), // tail root, top
    Offset(-1.06, -0.42), // upper tail feather
    Offset(-0.98, -0.10), // tail notch
    Offset(-1.12, 0.24), // lower tail feather
    Offset(-0.56, 0.22), // tail root, bottom
    Offset(-0.20, 0.42), // belly
    Offset(0.30, 0.40), // lower chest
    Offset(0.62, 0.14), // chest
    Offset(0.80, -0.10), // throat
    Offset(0.96, -0.34), // beak base, below
  ];

  void _birdLowPoly(Canvas canvas, double w, double h) {
    final r = game.birdR;
    final base = game.character.color;
    final lit = Color.lerp(base, Colors.white, 0.62)!;
    final light = Color.lerp(base, Colors.white, 0.34)!;
    final mid = Color.lerp(base, Colors.white, 0.05)!;
    final shade = Color.lerp(base, Colors.black, 0.22)!;
    final deep = Color.lerp(base, Colors.black, 0.42)!;
    final sil = birdSilhouetteTest;
    Color c(Color v) => sil ? Colors.black : v;

    final groundY = game.groundY;
    final lift = ((groundY - game.birdY) / (h * 0.55)).clamp(0.0, 1.0);
    if (!sil) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(game.birdX, groundY + h * 0.004),
          width: r * (2.0 - lift * 0.7),
          height: r * 0.30,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.20 * (1 - lift)),
      );
    }

    canvas.save();
    canvas.translate(game.birdX, game.birdY);
    canvas.rotate(game.rot);
    final flap = game.wingT.clamp(0.0, 1.0);
    canvas.scale(1 + flap * 0.06, 1 - flap * 0.05);

    Offset pt(Offset o) => Offset(o.dx * r, o.dy * r);
    final outline = Path()..addPolygon([for (final o in _birdOutline) pt(o)], true);

    // Base fill, then flat facets clipped to the outline, then the low-poly edge.
    canvas.drawPath(outline, Paint()..color = c(mid));

    canvas.save();
    canvas.clipPath(outline);

    // head
    _tri(canvas, pt(const Offset(0.72, -0.78)), pt(const Offset(0.52, -0.80)),
        pt(const Offset(0.60, -0.54)), c(lit));
    _tri(canvas, pt(const Offset(0.52, -0.80)), pt(const Offset(0.34, -0.68)),
        pt(const Offset(0.52, -0.44)), c(light));
    _tri(canvas, pt(const Offset(0.60, -0.54)), pt(const Offset(0.80, -0.10)),
        pt(const Offset(0.96, -0.34)), c(mid));
    // body
    _tri(canvas, pt(const Offset(0.26, -0.48)), pt(const Offset(-0.30, -0.42)),
        pt(const Offset(-0.12, -0.06)), c(lit));
    _tri(canvas, pt(const Offset(0.26, -0.48)), pt(const Offset(-0.12, -0.06)),
        pt(const Offset(0.30, 0.06)), c(light));
    _tri(canvas, pt(const Offset(0.30, 0.06)), pt(const Offset(0.62, 0.14)),
        pt(const Offset(0.30, 0.40)), c(mid));
    _tri(canvas, pt(const Offset(-0.12, -0.06)), pt(const Offset(0.30, 0.06)),
        pt(const Offset(0.30, 0.40)), c(shade));
    _tri(canvas, pt(const Offset(-0.12, -0.06)), pt(const Offset(0.30, 0.40)),
        pt(const Offset(-0.20, 0.42)), c(deep));
    _tri(canvas, pt(const Offset(-0.30, -0.42)), pt(const Offset(-0.12, -0.06)),
        pt(const Offset(-0.20, 0.42)), c(shade));
    // tail
    _tri(canvas, pt(const Offset(-0.60, -0.28)), pt(const Offset(-1.06, -0.42)),
        pt(const Offset(-0.98, -0.10)), c(shade));
    _tri(canvas, pt(const Offset(-0.56, 0.22)), pt(const Offset(-1.12, 0.24)),
        pt(const Offset(-0.98, -0.10)), c(deep));

    // beak: two facets, warm on top and darker below
    final beakTop = sil ? Colors.black : const Color(0xFFF79A3E);
    final beakLow = sil ? Colors.black : const Color(0xFFC9541F);
    _tri(canvas, pt(const Offset(1.34, -0.44)), pt(const Offset(0.94, -0.58)),
        pt(const Offset(0.96, -0.34)), beakTop);
    _tri(canvas, pt(const Offset(1.34, -0.44)), pt(const Offset(0.96, -0.34)),
        pt(const Offset(0.80, -0.10)), beakLow);
    canvas.restore();

    // low-poly edge, drawn on the outline only
    if (!sil) {
      canvas.drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.05
          ..color = Color.lerp(base, Colors.black, 0.30)!,
      );
    }

    // eye: a dark facet with a bright glint
    _tri(canvas, pt(const Offset(0.66, -0.62)), pt(const Offset(0.80, -0.60)),
        pt(const Offset(0.68, -0.46)), c(sil ? Colors.black : const Color(0xFF1F2937)));
    if (!sil) {
      _tri(canvas, pt(const Offset(0.69, -0.60)), pt(const Offset(0.74, -0.585)),
          pt(const Offset(0.70, -0.53)), const Color(0xFF7FE3EF));
    }

    // wing: one swept plane pivoting on the shoulder
    final wingAngle = flap > 0 ? -0.55 + (1 - flap) * 0.75 : math.sin(game.wingT * 2) * 0.05;
    canvas.save();
    canvas.translate(0.02 * r, -0.30 * r);
    canvas.rotate(wingAngle);
    _tri(canvas, Offset(0.02 * r, 0.04 * r), Offset(-0.32 * r, -0.60 * r),
        Offset(-0.52 * r, 0.00 * r), c(light));
    _tri(canvas, Offset(-0.32 * r, -0.60 * r), Offset(-0.80 * r, -0.28 * r),
        Offset(-0.52 * r, 0.00 * r), c(shade));
    canvas.restore();

    canvas.restore();
  }

  /// The player bird, in the art of the bird the player actually selected.
  ///
  /// The player drew every bird as a flap cycle, so the bird flies from frames:
  /// the engine advances [GameEngine.animPhase] on wall-clock time and the
  /// painter picks the cell. The body still leans into the climb and bobs with
  /// the beat, so a frame is never a still picture sliding about.
  void _birdSprite(Canvas canvas, double w, double h) {
    final anim = BirdSprites.anim(game.character.id);
    if (anim == null) return;

    final r = game.birdR;
    final groundY = game.groundY;
    final lift = ((groundY - game.birdY) / (h * 0.55)).clamp(0.0, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(game.birdX, groundY + h * 0.004),
        width: r * (2.0 - lift * 0.7) * birdDrawScale,
        height: r * 0.30 * birdDrawScale,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.20 * (1 - lift)),
    );

    // Every bird is drawn to the same height, so the character's own scale is
    // the whole size ladder, small bird first, squeezed at the top so the
    // biggest birds do not fill the tightest gap, with each bird's own step
    // down on top of that (see [drawScaleFor] and [playScaleFor]). The
    // width follows the art: a long bird reaches further without being
    // stretched.
    final dh = r * 2.55 * playScaleFor(game.character.id, game.character.scale) * birdDrawScale;
    final dw = dh * anim.aspect;
    final dst = Rect.fromLTWH(-dw / 2, -dh / 2, dw, dh);
    final n = anim.frames;
    final frame = ((game.animPhase % 1.0) * n).floor().clamp(0, n - 1);
    // The atlas is drawn well under its own pixel size at this scale, where
    // plain bilinear is enough. Medium asks for mipmaps on every draw, which
    // is the one image cost that used to repeat every frame.
    final paint = Paint()..filterQuality = FilterQuality.low;
    // A hit flashes the bird red, so the crash reads as the bird getting hurt.
    if (game.hurt > 0.01) {
      paint.colorFilter = ColorFilter.mode(
        const Color(0xFFFF3B30).withValues(alpha: game.hurt.clamp(0.0, 1.0) * 0.8),
        BlendMode.srcATop,
      );
    }

    canvas.save();
    canvas.translate(game.birdX, game.birdY);
    canvas.rotate(game.rot);

    final lead = (game.vy / 700).clamp(-1.0, 1.0);
    final energy = game.flapEnergy.clamp(0.0, 1.0);
    final dive = (game.vy / (1.05 * h)).clamp(0.0, 1.0);
    final hurt = game.hurt.clamp(0.0, 1.0);
    // The nose comes up on a flap and the bird drops behind its wings on the
    // dive, with a slow sway so it never sits on a straight vertical line.
    canvas.rotate(0.10 * lead);
    canvas.rotate(-0.05 * math.sin(energy * math.pi));
    canvas.translate(
      math.sin(game.time * 4.4) * r * 0.05,
      math.sin(game.time * 4.4 + 0.9) * r * 0.06 * (1 - energy),
    );
    // The four birds that keep their body moving at rest breathe here too: a
    // slow rise and a hair of tilt on top of the beat, so the dragon, Jade,
    // Grumpy and the fluffy bat never sit frozen between frames. Every other
    // bird is left exactly as it was.
    if (kIdleBirds.contains(game.character.id)) {
      canvas.translate(0, math.sin(game.time * 1.85) * r * 0.05);
      canvas.rotate(math.sin(game.time * 1.85 + 1.2) * 0.02);
    }
    canvas.scale(
      1 + 0.07 * energy - 0.03 * dive + 0.10 * hurt,
      1 - 0.08 * energy + 0.05 * dive - 0.08 * hurt,
    );
    // Stinger's pack only ever drew two frames, and two frames next to the
    // eight-frame birds read as a still picture sliding about. The frames still
    // switch, and the wing beat is carried by the body: a pump on the beat,
    // twice per cycle to match the two cells, so the bee is moving at 60fps
    // even on the frames where the art does not change.
    if (kPumpedFlap.contains(game.character.id) && n <= 2) {
      final beat = math.sin(game.animPhase * 2 * math.pi * 2);
      canvas.translate(0, -beat * r * 0.045);
      canvas.scale(1 - 0.035 * beat, 1 + 0.06 * beat);
    }
    canvas.drawImageRect(anim.atlas, anim.rect(frame), dst, paint);
    canvas.restore();
  }

  /// The shield breaking: a ring thrown off the bird, opening fast and gone in
  /// half a second, drawn in four arcs so it reads as broken rather than as a
  /// circle that grew. This is the moment that says the hit was taken, not
  /// missed.
  void _shieldBreak(Canvas canvas, double w, double h) {
    final t = 1.0 - game.shieldBreak.clamp(0.0, 1.0);
    final r = game.birdR * (1.1 + 2.4 * t);
    final a = (1.0 - t) * 0.85;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, game.birdR * 0.16 * (1 - t))
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF7DD3FC).withValues(alpha: a);
    final c = Offset(game.birdX, game.birdY);
    for (var i = 0; i < 4; i++) {
      final start = i * math.pi / 2 + 0.30 + t * 0.5;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        start,
        math.pi / 2 - 0.55,
        false,
        paint,
      );
    }
    // The pieces fly out from the rim.
    final shard = Paint()..color = const Color(0xFFE0F2FE).withValues(alpha: a);
    for (var i = 0; i < 6; i++) {
      final ang = i * math.pi / 3 + 0.4;
      final d = r * (1.0 + 0.10 * t);
      canvas.drawCircle(
        Offset(c.dx + math.cos(ang) * d, c.dy + math.sin(ang) * d),
        math.max(1.0, game.birdR * 0.09 * (1 - t)),
        shard,
      );
    }
  }

  void _bird(Canvas canvas, double w, double h) {
    // Swallowed: the egg has it.
    if (game.birdInEgg) return;
    if (spriteBird) {
      _birdSprite(canvas, w, h);
      return;
    }
    if (lowPolyBird) {
      _birdLowPoly(canvas, w, h);
      return;
    }
    final r = game.birdR;
    final base = game.character.color;
    final dark = Color.lerp(base, Colors.black, 0.30)!;
    final light = Color.lerp(base, Colors.white, 0.55)!;
    final dead = game.phase == GamePhase.dead;
    // How hard the bird is climbing (negative) or falling (positive), and the
    // wing beat, both reused for the body movement below.
    final lead = (game.vy / 700).clamp(-1.0, 1.0);
    final beat = math.sin(game.time * 7.5);

    // Contact shadow on the ground: it shrinks as the bird climbs, which is
    // what sells the height without any extra art.
    final groundY = game.groundY;
    final lift = ((groundY - game.birdY) / (h * 0.55)).clamp(0.0, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(game.birdX, groundY + h * 0.004),
        width: r * (2.0 - lift * 0.7),
        height: r * 0.30,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.20 * (1 - lift)),
    );

    final bodyW = const [1.02, 1.12, 1.16][birdStyle];
    final bodyH = const [0.98, 0.84, 1.04][birdStyle];
    final headR = const [0.62, 0.52, 0.66][birdStyle];
    final beakLen = const [1.02, 1.34, 1.16][birdStyle];

    canvas.save();
    canvas.translate(game.birdX, game.birdY);
    canvas.rotate(game.rot);
    // The body travels with the beat instead of the wings doing all the work:
    // it lifts on the upstroke and rocks slowly side to side.
    canvas.translate(0, -r * (0.06 + 0.05 * game.wingT.clamp(0.0, 1.0)) * beat);
    canvas.rotate(0.05 * math.sin(game.time * 2.1));

    // Squash on the flap, stretch on the fall.
    final flap = game.wingT.clamp(0.0, 1.0);
    canvas.scale(1 + flap * 0.09, 1 - flap * 0.07);

    // Tail feathers.
    final tail = Path()
      ..moveTo(-r * bodyW * 0.86, -r * 0.12)
      ..lineTo(-r * (bodyW + 0.62), -r * 0.34)
      ..lineTo(-r * (bodyW + 0.48), -r * 0.02)
      ..lineTo(-r * (bodyW + 0.66), r * 0.22)
      ..lineTo(-r * bodyW * 0.86, r * 0.16)
      ..close();
    canvas.drawPath(tail, Paint()..color = Color.lerp(base, Colors.black, 0.45)!);

    // Body: a teardrop, wider at the chest than at the tail.
    final body = Path()
      ..moveTo(-r * bodyW * 0.92, r * 0.02)
      ..cubicTo(-r * bodyW * 0.98, -r * bodyH * 0.86, -r * bodyW * 0.28, -r * bodyH * 1.08, r * bodyW * 0.40, -r * bodyH * 0.88)
      ..cubicTo(r * bodyW * 0.98, -r * bodyH * 0.72, r * bodyW * 1.02, r * bodyH * 0.18, r * bodyW * 0.58, r * bodyH * 0.64)
      ..cubicTo(r * bodyW * 0.08, r * bodyH * 1.06, -r * bodyW * 0.78, r * bodyH * 0.78, -r * bodyW * 0.92, r * 0.02)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.6, -0.9),
          end: const Alignment(0.5, 1.0),
          colors: [light, base, dark],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 1.5)),
    );
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, r * 0.055)
        ..color = Colors.black.withValues(alpha: 0.22),
    );

    // Belly light.
    canvas.save();
    canvas.clipPath(body);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-r * 0.10, r * 0.46), width: r * 1.30, height: r * 0.62),
      Paint()..color = Colors.white.withValues(alpha: 0.30),
    );
    canvas.restore();

    // Wing: three feathers on a continuous cycle, faster right after a tap.
    final idle = 0.26 + 0.26 * math.sin(game.time * 7.5);
    final wingAngle = flap > 0 ? -0.95 + (1 - flap) * 0.9 : idle;
    canvas.save();
    canvas.translate(-r * 0.10, -r * 0.05);
    canvas.rotate(wingAngle);
    final wing = Path()
      ..moveTo(0, 0)
      ..cubicTo(-r * 0.52, -r * 0.08, -r * 0.82, r * 0.18, -r * 0.66, r * 0.40)
      ..cubicTo(-r * 0.38, r * 0.30, -r * 0.14, r * 0.20, 0, 0)
      ..close();
    canvas.drawPath(
      wing,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.2, -1.0),
          end: const Alignment(-0.4, 0.9),
          colors: [Color.lerp(base, Colors.white, 0.55)!, Color.lerp(base, Colors.white, 0.18)!],
        ).createShader(Rect.fromCircle(center: Offset(-r * 0.3, r * 0.1), radius: r)),
    );
    canvas.drawPath(
      wing,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, r * 0.04)
        ..color = Colors.white.withValues(alpha: 0.55),
    );
    final feather = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, r * 0.05)
      ..strokeCap = StrokeCap.round
      ..color = dark.withValues(alpha: 0.45);
    for (var i = 1; i <= 2; i++) {
      final t = i / 3.0;
      canvas.drawLine(Offset(-r * 0.08, r * 0.02), Offset(-r * 0.70 * t - r * 0.16, r * 0.34 * t + r * 0.08), feather);
    }
    canvas.restore();

    // Head sits on the front of the body.
    // The head leads the climb and drops back on the way down.
    final headCenter = Offset(
      r * bodyW * 0.44 + r * 0.10 * (-lead),
      -r * bodyH * 0.56 - r * 0.08 * (-lead) + r * 0.035 * beat,
    );
    canvas.drawCircle(
      headCenter,
      r * headR,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.7, -1.0),
          end: const Alignment(0.6, 0.9),
          colors: [light, base, dark],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(center: headCenter, radius: r * headR)),
    );

    // Beak: upper mandible lighter, lower darker, so it reads as a beak.
    final beakTip = Offset(r * (bodyW * 0.44 + headR * 0.62 + beakLen * 0.62), headCenter.dy + r * 0.10);
    final upper = Path()
      ..moveTo(headCenter.dx + r * headR * 0.55, headCenter.dy - r * 0.10)
      ..quadraticBezierTo(beakTip.dx - r * 0.06, beakTip.dy - r * 0.12, beakTip.dx, beakTip.dy)
      ..lineTo(headCenter.dx + r * headR * 0.52, headCenter.dy + r * 0.12)
      ..close();
    final lower = Path()
      ..moveTo(headCenter.dx + r * headR * 0.52, headCenter.dy + r * 0.12)
      ..lineTo(beakTip.dx, beakTip.dy)
      ..quadraticBezierTo(beakTip.dx - r * 0.20, beakTip.dy + r * 0.24, headCenter.dx + r * headR * 0.48, headCenter.dy + r * 0.30)
      ..close();
    canvas.drawPath(upper, Paint()..color = const Color(0xFFFB923C));
    canvas.drawPath(lower, Paint()..color = const Color(0xFFEA580C));

    // Eye.
    final eye = Offset(headCenter.dx + r * headR * 0.36, headCenter.dy - r * headR * 0.28);
    canvas.drawCircle(eye, r * headR * 0.52, Paint()..color = Colors.white);
    if (dead) {
      final p = Paint()
        ..color = const Color(0xFF111827)
        ..strokeWidth = math.max(1.4, r * 0.09)
        ..strokeCap = StrokeCap.round;
      final s = r * headR * 0.30;
      canvas.drawLine(Offset(eye.dx - s, eye.dy - s), Offset(eye.dx + s, eye.dy + s), p);
      canvas.drawLine(Offset(eye.dx + s, eye.dy - s), Offset(eye.dx - s, eye.dy + s), p);
    } else {
      canvas.drawCircle(eye, r * headR * 0.27, Paint()..color = const Color(0xFF111827));
      canvas.drawCircle(
        Offset(eye.dx - r * headR * 0.09, eye.dy - r * headR * 0.10),
        r * headR * 0.09,
        Paint()..color = Colors.white,
      );
      // A lid line keeps the eye from looking like a sticker.
      canvas.drawArc(
        Rect.fromCircle(center: eye, radius: r * headR * 0.52),
        math.pi * 1.05,
        math.pi * 0.9,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, r * 0.045)
          ..color = Colors.black.withValues(alpha: 0.22),
      );
    }

    // Rim light along the top of the body.
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r * bodyW * 0.92),
      math.pi * 1.18,
      math.pi * 0.46,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, r * 0.05)
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.38),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => true;
}
