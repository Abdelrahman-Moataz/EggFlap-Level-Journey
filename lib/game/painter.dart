import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'engine.dart';
import 'sprites.dart';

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
    _finishGate(canvas, w, h);
    _pipes(canvas, w, h);
    _ground(canvas, w, h);
    _particles(canvas);
    _bird(canvas, w, h);
    _popups(canvas);

    if (game.flash > 0) {
      canvas.drawRect(
        Rect.fromLTWH(-20, -20, w + 40, h + 40),
        Paint()
          ..color = (game.phase == GamePhase.cleared
                  ? const Color(0xFFFDE047)
                  : const Color(0xFFFF5050))
              .withValues(alpha: game.flash * 0.35),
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

  static final Map<String, Shader> _shaderCache = {};

  Shader _cached(String key, Shader Function() build) =>
      _shaderCache.putIfAbsent(key, build);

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
    }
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
    // Far to near. A nearer layer takes more of the world's scroll, so the
    // depth reads as depth instead of one flat sheet moving past.
    _hillLayer(canvas, w, h, theme.hillDark, h * 0.63, h * 0.075, scroll * 0.02, 0.70, 0.28);
    _hillLayer(canvas, w, h, theme.hillDark, h * 0.72, h * 0.055, scroll * 0.05, 1.00, 0.55);
    _hillLayer(canvas, w, h, theme.hill, h * 0.82, h * 0.045, scroll * 0.10, 1.35, 0.85);
  }

  // Hills are rebuilt from ~75 sine points per layer, per frame. Recording
  // each layer into a picture and reusing it while the scroll offset stays
  // inside a 2px bucket turns that into one drawPicture call for most frames.
  // Same picture, same pixels, far less work per frame - which is what costs
  // frames on the web build.
  static final Map<String, ui.Picture> _hillPics = {};

  void _hillLayer(Canvas canvas, double w, double h, Color color, double baseY, double amp, double offsetPx, double freq, double alpha) {
    final off = (offsetPx % 20000);
    final bucket = (off / 2).round() * 2.0;
    final key = '${color.toARGB32()}-${baseY.round()}-${amp.round()}-$freq-$alpha-'
        '${w.round()}-${h.round()}-${bucket.round()}';
    var pic = _hillPics[key];
    if (pic == null) {
      if (_hillPics.length > 120) _hillPics.clear();
      final rec = ui.PictureRecorder();
      final pc = Canvas(rec);
      final path = Path()..moveTo(-20, h + 20);
      for (var x = -20.0; x <= w + 20; x += 6) {
        final xx = x + bucket;
        final y = baseY +
            math.sin(xx * 0.010 * freq) * amp +
            math.sin(xx * 0.027 * freq) * amp * 0.45;
        path.lineTo(x, y);
      }
      path
        ..lineTo(w + 20, h + 20)
        ..close();
      pc.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
      pic = rec.endRecording();
      _hillPics[key] = pic;
    }
    canvas.drawPicture(pic);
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
    final glow = 0.55 + 0.45 * math.sin(game.time * 3);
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

  void _ground(Canvas canvas, double w, double h) {
    final theme = game.theme;
    final groundH = h * 0.055;
    canvas.drawRect(Rect.fromLTWH(0, h - groundH, w, groundH), Paint()..color = theme.ground);
    // The stripe band only has 24 distinct positions; record it once per
    // position instead of drawing ~20 rects every frame.
    final offset = (game.scrollPx % 24).roundToDouble();
    final key = '${theme.ground.toARGB32()}-${w.round()}-${h.round()}-${offset.round()}';
    var pic = _groundPics[key];
    if (pic == null) {
      if (_groundPics.length > 60) _groundPics.clear();
      final rec = ui.PictureRecorder();
      final pc = Canvas(rec);
      final stripe = Paint()..color = Colors.white.withValues(alpha: 0.18);
      for (var x = -24.0; x < w + 24; x += 24) {
        pc.drawRect(Rect.fromLTWH(x - offset, h - groundH, 12, groundH), stripe);
      }
      pic = rec.endRecording();
      _groundPics[key] = pic;
    }
    canvas.drawPicture(pic);
  }

  // static: a new GamePainter is built on every rebuild, so instance fields
  // do not survive from frame to frame.
  static final Paint _particlePaint = Paint();

  void _particles(Canvas canvas) {
    // One Paint for the whole layer instead of one per particle.
    for (final p in game.particles) {
      final alpha = (p.life / p.max).clamp(0.0, 1.0);
      _particlePaint.color = p.color.withValues(alpha: alpha);
      canvas.drawCircle(Offset(p.x, p.y), p.r, _particlePaint);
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
  /// Every bird is drawn in layers: a back, a wing that pivots on the shoulder,
  /// then a front with the head and feet, so the wing beats while the body
  /// holds still.
  void _birdSprite(Canvas canvas, double w, double h) {
    final id = game.character.id;
    final body = BirdSprites.body(id);
    if (body == null) return;

    final r = game.birdR;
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

    final dh = r * 3.1;
    final dw = dh * body.width / body.height;
    final dst = Rect.fromLTWH(-dw / 2, -dh / 2, dw, dh);
    final src = Rect.fromLTWH(0, 0, body.width.toDouble(), body.height.toDouble());
    final paint = Paint()..filterQuality = FilterQuality.medium;
    // A hit flashes the bird red, so the crash reads as the bird getting hurt.
    if (game.hurt > 0.01) {
      paint.colorFilter = ColorFilter.mode(
        const Color(0xFFFF3B30).withValues(alpha: game.hurt.clamp(0.0, 1.0) * 0.8),
        BlendMode.srcATop,
      );
    }

    // wingT is 0.14 right after a tap and decays; t sweeps 0 -> 1 over it.
    // One full flap is 30 degrees up, 30 down, back up, then it eases into the
    // idle flutter so the changeover never pops.
    final t = game.wingT > 0 ? (1 - (game.wingT / 0.14).clamp(0.0, 1.0)) : 1.0;
    final idle = 0.26 * math.sin(game.time * 4.4);
    final cycle = -0.64 * math.cos(2 * math.pi * t);
    final ease = ((t - 0.70) / 0.30).clamp(0.0, 1.0);
    final ang = game.wingT > 0 ? cycle * (1 - ease) + idle * ease : idle;

    canvas.save();
    canvas.translate(game.birdX, game.birdY);
    canvas.rotate(game.rot);

    // Squash on the flap, stretch on the dive, plus a small idle bob, so the
    // body is never a rigid shape sliding up and down.
    final energy = game.flapEnergy.clamp(0.0, 1.0);
    final dive = (game.vy / (1.05 * h)).clamp(0.0, 1.0);
    // A slow sideways sway and a body bob keep the bird off a perfectly
    // straight vertical line, and the snap tilts the nose up on a flap.
    canvas.translate(math.sin(game.time * 4.4) * r * 0.07,
        math.sin(game.time * 4.4 + 0.9) * r * 0.10 * (1 - energy));
    canvas.rotate(-0.07 * math.sin(energy * math.pi));
    final hurt = game.hurt.clamp(0.0, 1.0);
    canvas.scale(1 + 0.13 * energy - 0.05 * dive + 0.12 * hurt,
        1 - 0.15 * energy + 0.08 * dive - 0.10 * hurt);
    // The tail end swings under the wings, so the body is never a still shape.
    final wag = 0.07 * math.sin(game.time * 4.4 + 1.1) * (1 - energy * 0.5);
    canvas.translate(0, dh * 0.22);
    canvas.rotate(wag);
    canvas.translate(0, -dh * 0.22);

    final rig = BirdSprites.rig(id);
    if (rig != null && rig.isNotEmpty) {
      void wing(WingRig w, double a) {
        final piv = Offset(dst.left + w.px / body.width * dw, dst.top + w.py / body.height * dh);
        final wsrc = Rect.fromLTWH(0, 0, w.image.width.toDouble(), w.image.height.toDouble());
        canvas.save();
        canvas.translate(piv.dx, piv.dy);
        canvas.rotate(a * w.dir);
        canvas.translate(-piv.dx, -piv.dy);
        canvas.drawImageRect(w.image, wsrc, dst, paint);
        canvas.restore();
      }

      // Far wings behind the body, near wings in front of it: both have to
      // sweep, or the near one looks pinned.
      for (final w in rig.where((w) => !w.front)) {
        wing(w, ang);
      }
      canvas.drawImageRect(body, src, dst, paint);
      for (final w in rig.where((w) => w.front)) {
        wing(w, ang);
      }
    } else {
      // One image: the beat shows as a short lift and squash, which is what the
      // wings baked into the art are doing anyway.
      final beat = game.wingT > 0 ? math.cos(2 * math.pi * t) : idle * 4.0;
      canvas.translate(0, -0.05 * dh * beat);
      canvas.scale(1, 1 + 0.05 * beat);
      canvas.drawImageRect(body, src, dst, paint);
    }
    canvas.restore();
  }

  void _bird(Canvas canvas, double w, double h) {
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
    final headCenter = Offset(r * bodyW * 0.44, -r * bodyH * 0.56);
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
