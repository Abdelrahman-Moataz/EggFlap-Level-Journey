import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models.dart';
import 'environments.dart';

enum GamePhase { ready, playing, dead, cleared }

/// Verification-only autopilot. Compiled out unless the build passes
/// --dart-define=EGG_AUTO=true, which the shipped bundle never does.
const bool kAutoPilot = bool.fromEnvironment('EGG_AUTO');

/// Verification-only: keeps the bird hovering so a clear can be captured with
/// real pipes on screen. Off in every shipped build.
const bool kHoldBird = bool.fromEnvironment('EGG_AUTO_CLEAR');

class Pipe {
  Pipe({
    required this.x,
    required this.base,
    required this.gap,
    required this.amp,
    required this.phase,
    required this.oscSpeed,
    required this.hasEgg,
    required this.eggY,
    required this.eggBob,
  }) : top = base;

  double x;
  final double base;
  final double gap;
  final double amp;
  final double phase;
  final double oscSpeed;
  final bool hasEgg;
  double top;
  double eggY;
  final double eggBob;
  bool passed = false;
  bool eggTaken = false;
  /// The approach line for a pipe has already been said.
  bool nearSaid = false;
}

class Particle {
  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.max,
    required this.color,
    required this.r,
    this.shard = false,
    this.angle = 0,
    this.spin = 0,
  });
  double x, y, vx, vy, life;
  final double max, r;
  final Color color;

  /// A piece of broken pipe: a short segment that tumbles, instead of a dot.
  final bool shard;
  double angle;
  final double spin;
}

class Popup {
  Popup({
    required this.x,
    required this.y,
    required this.text,
    required this.color,
    this.scale = 1,
    this.life = 0.9,
  });
  double x, y, life;
  final String text;
  final Color color;
  final double scale;
}

class Star {
  Star({required this.x, required this.y, required this.r, required this.tw});
  final double x, y, r, tw;
}

class Cloud {
  Cloud({required this.x, required this.y, required this.s, required this.sp});
  double x, y;
  final double s, sp;
}

/// The game itself: physics, pipes, eggs, particles and scoring.
/// It knows nothing about widgets, so it is easy to read and to test.
class EggGame {
  EggGame({
    required this.level,
    required this.character,
    required this.perk,
    this.endless = false,
    int? seed,
  })  : rand = math.Random(seed),
        theme = level.theme,
        _shieldLeft = perk.shield ? 1 : 0;

  final LevelConfig level;
  final CharacterData character;
  final Perk perk;
  final Environment theme;
  final bool endless;
  final math.Random rand;

  /// Logical coordinate system: the width is always 400 units and the
  /// height follows the real screen, so the game looks the same everywhere.
  static const double logicalWidth = 400;

  double width = 400;
  double height = 700;

  double get birdX => width * 0.27 + _birdDX;

  /// Horizontal drift used only by the finale, so the bird can move from its
  /// play lane into the middle of the opening egg.
  double _birdDX = 0;
  double get birdR => height * 0.029;
  double get pipeW => width * 0.135;
  double get groundY => height - height * 0.055;

  GamePhase phase = GamePhase.ready;

  /// Cinder's save: one crash per run is forgiven, then it is gone.
  int _shieldLeft;

  /// Shields in hand. A save is only fair if the player can see it coming.
  int get shields => _shieldLeft;

  /// Kaser Hawa: the run's own speed multiplier. It only climbs - every pipe
  /// adds a step and every tenth pipe doubles it for two seconds - unless an
  /// egg is taken, which is the only brake in the mode.
  double kaserMul = 1;
  double _kaserBurst = 0;
  int kaserPips = 0;
  bool _kaserFastSaid = false;

  /// The multiplier actually applied to the world this frame.
  double get kaserSpeed =>
      !level.kaser ? 1.0 : kaserMul * (_kaserBurst > 0 ? 2.0 : 1.0);
  double time = 0;
  double bgScroll = 0;

  /// How far the world has scrolled, in logical pixels. Every layer in the
  /// painter moves at a fraction of this, which is what makes the parallax
  /// line up with the pipes instead of racing past them.
  double scrollPx = 0;
  double windT = 0;
  double wingT = 0;

  /// How far through its flap cycle the bird is, 0..1. The cycle is advanced on
  /// wall-clock time and runs faster right after a tap, so the wings beat with
  /// the player's rhythm and the animation looks the same on a phone that
  /// drops frames as on one that does not.
  double animPhase = 0;

  double birdY = 0;
  double vy = 0;

  /// The place's air on this frame, for the painter's wind streaks.
  double airPush = 0;
  double rot = 0;
  double rotVel = 0;

  /// 1 on the frame the bird is hit and fading out: the hurt flash and squash.
  double hurt = 0;

  /// A shield eating a hit is not a death, so it gets its own flash and its
  /// own moment: a blue light and a ring that breaks around the bird. The red
  /// flash belongs to dying alone, which is what made a save read as a bug.
  double shieldFlash = 0;
  double shieldBreak = 0;

  /// The last time the near line was said, so a run cannot repeat it.
  double _nearSaidAt = -100;

  final List<Pipe> pipes = [];
  final List<Particle> particles = [];
  final List<Popup> popups = [];
  final List<Star> stars = [];
  final List<Cloud> clouds = [];

  int passed = 0;
  int eggs = 0;

  /// Eggs taken this run, for a bird whose perk pays every fifth one.
  int _eggsTaken = 0;
  int totalEggs = 0;
  int combo = 0;

  double comboTimer = 0;
  double shake = 0;
  double flash = 0;
  double hitstop = 0;
  double deadTimer = 0;
  double clearTimer = 0;

  /// The finish gate, once the last pipe is behind the bird.
  double finishX = -1000;
  bool finishing = false;

  /// 1 right after a flap and decaying: drives the squash and stretch.
  double flapEnergy = 0;

  /// True on the last level once it is cleared: the tour's ending plays
  /// instead of the usual level-clear tick.
  bool finale = false;

  /// Seconds since the finale started. The first two seconds are the whole
  /// show: the pipes burst, the Eggstar rises, the bird goes up into it.
  double finaleT = 0;
  double _confettiT = 0;

  /// Called for sounds and for the screens: 'flap', 'point', 'egg',
  /// 'die', 'clear', 'start'.
  void Function(String type, Map<String, dynamic> data)? onEvent;

  void _emit(String type, [Map<String, dynamic> data = const {}]) {
    onEvent?.call(type, data);
  }

  void resize(double cssWidth, double cssHeight) {
    width = logicalWidth;
    height = logicalWidth * (cssHeight / cssWidth);
    if (phase == GamePhase.ready) birdY = height * 0.42;
    _buildScenery();
  }

  void _buildScenery() {
    stars
      ..clear()
      ..addAll(List.generate(46, (_) => Star(
            x: rand.nextDouble() * width,
            y: rand.nextDouble() * height,
            r: rand.nextDouble() * 1.4 + 0.4,
            tw: rand.nextDouble() * 6,
          )));
    clouds
      ..clear()
      ..addAll(List.generate(6, (_) => Cloud(
            x: rand.nextDouble() * width,
            y: height * (0.08 + rand.nextDouble() * 0.5),
            s: 0.5 + rand.nextDouble() * 0.9,
            sp: 0.02 + rand.nextDouble() * 0.05,
          )));
  }

  /// Start a fresh run.
  void reset() {
    phase = GamePhase.ready;
    time = 0;
    birdY = height * 0.42;
    vy = 0;
    rot = 0;
    rotVel = 0;
    hurt = 0;
    shieldFlash = 0;
    shieldBreak = 0;
    _nearSaidAt = -100;
    pipes.clear();
    particles.clear();
    popups.clear();
    passed = 0;
    eggs = 0;
    _eggsTaken = 0;
    kaserMul = 1;
    _kaserBurst = 0;
    kaserPips = 0;
    _kaserFastSaid = false;
    totalEggs = 0;
    combo = 0;
    comboTimer = 0;
    _shieldLeft = perk.shield ? 1 : 0;
    shake = 0;
    flash = 0;
    hitstop = 0;
    deadTimer = 0;
    clearTimer = 0;
    wingT = 0;
    animPhase = 0;
    bgScroll = 0;
    windT = 0;
    finishX = -1000;
    finishing = false;
    flapEnergy = 0;
    _confettiT = 0;
  }

  void flap() {
    if (phase == GamePhase.ready) {
      phase = GamePhase.playing;
      vy = -0.52 * height * perk.flap;
      wingT = 0.14;
      flapEnergy = 1;
      _emit('start');
      _emit('flap');
      return;
    }
    if (phase != GamePhase.playing) return;
    // A tap sets the climb instead of adding to it: pressing again while the
    // bird is already rising re-sets the same speed rather than stacking on top
    // of it, so a quick double tap cannot rocket the bird and a steady rhythm
    // gives a steady climb the player can steer.
    final base = 0.52 * height * perk.flap;
    vy = -base;
    wingT = 0.14;
    flapEnergy = 1;
    _emit('flap');
    _burst(birdX - birdR * 0.6, birdY + birdR * 0.4, 4, Colors.white, 0.35);
  }

  /// True while a pipe is still ahead of the bird and the run is live, so a
  /// press on the skip button will actually do something.
  bool get canSkipNow =>
      phase == GamePhase.playing && pipes.any((p) => p.x + pipeW > birdX - birdR);

  /// Takes out the next pipe ahead of the bird. The screen charges the skip
  /// before calling this. The skipped pipe scores nothing and its egg goes with
  /// it, so the star count stays honest.
  bool skipNextPipe() {
    if (!canSkipNow) return false;
    final i = pipes.indexWhere((p) => p.x + pipeW > birdX - birdR);
    if (i < 0) return false;
    final pipe = pipes.removeAt(i);
    if (pipe.hasEgg && !pipe.eggTaken) totalEggs--;
    popText('SKIP');
    return true;
  }

  /// A short word over the bird, for the HUD's own messages.
  void popText(String text) =>
      _popup(birdX + birdR * 2.2, birdY - birdR * 1.5, text, Colors.white);

  void update(double dt) {
    if (hitstop > 0) {
      hitstop -= dt;
      return;
    }
    time += dt;
    // The world scrolls at the pipe speed, a little slower while waiting on
    // the ready card so the scene stays calm before a run starts.
    final scrollSpeed = level.speed * width * (phase == GamePhase.ready ? 0.55 : 1.0) * kaserSpeed;
    if (_kaserBurst > 0) _kaserBurst = math.max(0, _kaserBurst - dt);
    scrollPx += scrollSpeed * dt;
    bgScroll = scrollPx / math.max(1.0, width);
    windT += dt;
    wingT = math.max(0, wingT - dt);
    if (shake > 0) shake = math.max(0, shake - dt * 3.2);
    if (flash > 0) flash = math.max(0, flash - dt * 3.5);
    if (shieldFlash > 0) shieldFlash = math.max(0, shieldFlash - dt * 2.2);
    if (shieldBreak > 0) shieldBreak = math.max(0, shieldBreak - dt * 1.6);
    if (comboTimer > 0) {
      comboTimer -= dt;
      if (comboTimer <= 0) combo = 0;
    }

    for (final c in clouds) {
      c.x -= c.sp * dt * 3;
      if (c.x < -60) {
        c.x = width + 60;
        c.y = height * (0.05 + rand.nextDouble() * 0.55);
      }
    }

    _updateParticles(dt);

    if (phase == GamePhase.ready) {
      if (kAutoPilot && time > 0.8) flap();
      birdY = height * 0.42 + math.sin(time * 2.4) * height * 0.012;
      rot = math.sin(time * 2.4) * 0.08;
      return;
    }
    if (phase == GamePhase.playing && kHoldBird) {
      birdY = height * 0.42;
      vy = 0;
      rot = 0;
    }
    if (phase == GamePhase.dead) {
      deadTimer += dt;
      hurt = math.max(0.0, hurt - dt * 2.5);
      vy += 2.0 * height * dt;
      birdY = math.min(groundY - birdR * 0.6, birdY + vy * dt);
      rot = math.min(math.pi / 2, rot + dt * 6);
      return;
    }
    if (phase == GamePhase.cleared) {
      clearTimer += dt;
      if (miniBurst) miniT += dt;
      if (finale) {
        finaleT += dt;
        // The bird does not float here: it climbs, slowly at first and then
        // straight up out of the frame, into the star.
        // It climbs steadily and stays in the frame until the light takes it,
        // nose up and wings beating, so the player watches it go in.
        vy = 0;
        final climb = finaleT < 0.25 ? 0.0 : math.min(finaleT - 0.25, 2.3);
        _birdDX += (width * 0.23 - _birdDX) * math.min(1.0, dt * 2.2);
        final target = height * (0.50 - 0.24 * (climb / 2.3));
        birdY += (target - birdY) * math.min(1.0, dt * 2.6);
        if (finaleT > 2.6) birdY -= height * 0.9 * (finaleT - 2.6) * dt;
        rot += (-0.12 - rot) * math.min(1.0, dt * 6);
        wingT = 0.10;
        if (_confettiT > 0.04 && finaleT < 3.0) {
          _confettiT = 0;
          _burst(rand.nextDouble() * width, height * 0.35,
              3, _confettiColors[rand.nextInt(_confettiColors.length)], 0.6, size: 1.1);
        }
        return;
      }
      _confettiT += dt;
      // Confetti keeps falling for the first couple of seconds of the party.
      if (_confettiT > 0.05 && clearTimer < 2.4) {
        _confettiT = 0;
        _burst(rand.nextDouble() * width, -height * 0.04, 4,
            _confettiColors[rand.nextInt(_confettiColors.length)], 0.45, size: 1.2);
      }
      for (final p in pipes) {
        p.x -= level.speed * width * dt * 0.25;
      }
      // The bird does not flap on after a clear: once the egg is up it flies
      // into it, is swallowed, and is gone. Before that it holds where the
      // player left it, wings still beating, so the move reads as deliberate.
      final enter = ((miniT - 0.45) / 0.60).clamp(0.0, 1.0);
      if (enter <= 0) {
        birdY += math.sin(time * 6) * height * 0.0015;
      } else if (enter < 1) {
        final e = 1 - math.pow(1 - enter, 2).toDouble();
        final from = miniBirdFrom;
        final to = miniEggCentre;
        // Up and over rather than a straight line, so the path is readable on
        // a phone: the bird lifts, crosses the screen, and drops into the egg.
        final ctrl = Offset(
          (from.dx + to.dx) * 0.5,
          math.min(from.dy, to.dy) - height * 0.14,
        );
        final u = 1 - e;
        final p = Offset(
          u * u * from.dx + 2 * u * e * ctrl.dx + e * e * to.dx,
          u * u * from.dy + 2 * u * e * ctrl.dy + e * e * to.dy,
        );
        _birdDX = p.dx - width * 0.27;
        birdY = p.dy;
        rot += (-0.40 - rot) * math.min(1.0, dt * 9);
        wingT = 0.09;
      } else {
        birdInEgg = true;
      }
      return;
    }
    if (phase != GamePhase.playing) return;

    _updatePlaying(dt);
  }

  void _updateParticles(double dt) {
    for (var i = particles.length - 1; i >= 0; i--) {
      final p = particles[i];
      p.life -= dt;
      if (p.life <= 0) {
        particles.removeAt(i);
        continue;
      }
      p.vy += 0.9 * height * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
    }
    for (var i = popups.length - 1; i >= 0; i--) {
      final p = popups[i];
      p.life -= dt;
      p.y -= dt * height * 0.06;
      if (p.life <= 0) popups.removeAt(i);
    }
  }

  /// The place's own air, in logical pixels per second squared. Rising and
  /// sinking columns sit at fixed distances along the level, a thermal pulses,
  /// and lightning jolts the bird up or down with a flash. Everything here is
  /// driven by distance travelled or by the clock, so it is repeatable.
  double _airAccel() {
    final lv = level;
    if (lv.updraft == 0 && lv.downdraft == 0 && lv.thermal == 0 && lv.lightning == 0) {
      airPush = 0;
      return 0;
    }
    var a = 0.0;
    final period = width * 0.92;
    final band = period * 0.46;
    final worldX = scrollPx + birdX;
    final inBand = (worldX % period) - period / 2;
    if (inBand.abs() < band / 2) {
      final edge = 1 - inBand.abs() / (band / 2);
      final column = (worldX / period).floor();
      final strength = column.isEven ? lv.updraft : lv.downdraft;
      if (strength > 0) a -= strength * edge * height * 1.30;
    }
    if (lv.thermal > 0) {
      final pulse = math.max(0.0, math.sin(time * 1.7));
      a -= lv.thermal * pulse * height * 0.50;
    }
    if (lv.lightning > 0) {
      final beat = (time % 3.4) / 3.4;
      if (beat < 0.11) {
        final k = math.sin(beat / 0.11 * math.pi);
        final dir = (time / 3.4).floor().isEven ? -1.0 : 1.0;
        a += dir * lv.lightning * k * height * 1.10;
      }
    }
    airPush = a;
    return a;
  }

  void _updatePlaying(double dt) {
    if (kAutoPilot) {
      Pipe? next;
      for (final p in pipes) {
        if (p.x + pipeW > birdX - birdR) {
          next = p;
          break;
        }
      }
      var target = height * 0.45;
      if (next != null && next.x < width * 0.9) target = next.top + next.gap * 0.5;
      target = target.clamp(height * 0.18, height * 0.64);
      if (birdY + vy * 0.12 > target - height * 0.04 && vy > -0.35 * height) flap();
      if (birdY > height * 0.64) flap();
    }
    final speed = level.speed * width * perk.pipeSpeed * kaserSpeed;
    final softStart = perk.softStart > 0 && time < perk.softStart ? 0.55 : 1.0;
    final gravity = 2.0 * height * perk.gravity * softStart;
    final terminal = 1.05 * height * perk.terminal;

    // The night world pushes the bird up and down with the wind.
    final windAccel = level.wind == 0 ? 0.0 : math.sin(windT * 1.1) * 0.45 * level.wind * height;

    // Lighter gravity at the top of the arc, so the bird hangs for a moment
    // instead of snapping over the apex. That hang is what makes the climb
    // feel like flying instead of a rigid object sliding up and down.
    final apex = vy.abs() < 0.10 * height ? 0.72 : 1.0;
    final airAccel = _airAccel();
    vy = (vy + (gravity * level.air * apex + windAccel + airAccel) * dt)
        .clamp(-1.4 * height, terminal);
    birdY += vy * dt;
    // The body swings towards the climb with a little lag rather than snapping
    // to the velocity every frame.
    final targetRot = (vy / (1.05 * height)).clamp(-0.50, 1.05);
    // A spring rather than a lerp: the body leans, overshoots a touch and
    // settles, which is what stops it reading as a sprite glued to a vector.
    rotVel += ((targetRot - rot) * 120.0 - rotVel * 15.0) * dt;
    rot += rotVel * dt;
    flapEnergy = math.max(0.0, flapEnergy - dt * 5.0);
    // A resting bird still beats its wings; a tap pushes the beat to nearly
    // double, which is what makes a flap read as a flap.
    animPhase = (animPhase + dt * (1.9 + 2.0 * flapEnergy)) % 1.0;

    // Ceiling: a soft bounce, not instant death.
    if (birdY < birdR * 0.9) {
      birdY = birdR * 0.9;
      vy = math.max(vy, height * 0.12);
    }
    if (birdY + birdR * 0.75 > groundY) {
      _die();
      return;
    }

    for (final pipe in pipes) {
      pipe.x -= speed * dt;
      if (pipe.amp != 0) {
        pipe.top = pipe.base + math.sin(time * pipe.oscSpeed + pipe.phase) * pipe.amp;
      }
    }
    pipes.removeWhere((p) => p.x + pipeW < -10);

    final last = pipes.isEmpty ? null : pipes.last;
    if (!finishing && (last == null || last.x < width - speed * level.spacing * perk.spacing)) {
      _spawnPipe();
    }

    // The finish gate scrolls in and the bird flies through it.
    if (finishing) {
      finishX -= speed * dt;
      if (finishX <= birdX) {
        _celebrate();
        return;
      }
    }

    // The drawing scale never touches the hit circle: it is a third of the
    // bird's own radius, the size it has been since the day he asked for a
    // smaller hitbox. A bigger drawing only means the player sees more of the
    // bird than a pipe can kill, which is the forgiving side to be wrong on.
    final hitR = birdR * perk.hitbox * 0.66;
    for (final pipe in pipes) {
      final topH = pipe.top;
      final botY = pipe.top + pipe.gap;
      if (_circleHitsRect(birdX, birdY, hitR, pipe.x, -1000, pipeW, topH + 1000) ||
          _circleHitsRect(birdX, birdY, hitR, pipe.x, botY, pipeW, height)) {
        if (_shieldLeft > 0) {
          // Cinder's save: the bird is lifted into the gap it just hit and the
          // run goes on. The pipe counts as passed but scores nothing, the same
          // as a skip, so a save cannot buy a star.
          _shieldLeft--;
          if (level.kaser) _emit('kaser_saved', {});
          birdY = (pipe.top + pipe.gap * 0.5).clamp(height * 0.12, height * 0.82);
          vy = 0;
          rot = 0;
          pipe.passed = true;
          shieldFlash = 0.7;
          shieldBreak = 1.0;
          shake = 0.5;
          _emit('shield_break', {'left': _shieldLeft});
          _popup(birdX, birdY - height * 0.07, 'SAVED', const Color(0xFF7DD3FC));
          _burst(birdX, birdY, 16, const Color(0xFF7DD3FC), 1.1);
          continue;
        }
        _die();
        return;
      }

      if (pipe.hasEgg && !pipe.eggTaken) {
        var ey = pipe.eggY + math.sin(time * 2 + pipe.eggBob) * height * 0.008;
        var ex = pipe.x + pipeW / 2;
        if (perk.magnet) {
          final d = math.sqrt(math.pow(birdX - ex, 2) + math.pow(birdY - ey, 2));
          if (d < height * 0.24) {
            pipe.eggY += (birdY - ey) * dt * 2.2;
            ex += (birdX - ex) * dt * 1.4;
          }
        }
        final dist = math.sqrt(math.pow(ex - birdX, 2) + math.pow(ey - birdY, 2));
        if (dist < (birdR + height * 0.022) * perk.eggReach) {
          pipe.eggTaken = true;
          combo++;
          comboTimer = 1.6 * perk.comboHold;
          _eggsTaken++;
          var value = (combo >= 6 ? 3 : (combo >= 3 ? 2 : 1)) + perk.eggValue;
          if (perk.streak > 0 && _eggsTaken % 5 == 0) value += perk.streak;
          eggs += value;
          _burst(ex, ey, 8 + value * 3, const Color(0xFFFDE047), 0.8);
          _popup(ex, ey, value > 1 ? '+$value x$combo' : '+1', const Color(0xFFFDE047));
          if (level.kaser) {
            // The only brake: an egg slows the world back down and fills a pip.
            kaserMul = math.max(1.0, kaserMul - 0.05);
            kaserPips++;
            if (kaserPips >= 3) {
              kaserPips = 0;
              _shieldLeft++;
              _emit('kaser_shield', {});
            }
            _emit('kaser_brake', {'mul': kaserMul});
          }
          _emit('egg', {'combo': combo, 'value': value});
        }
      }

      if (!pipe.passed && pipe.x + pipeW < birdX - birdR) {
        pipe.passed = true;
        passed++;
        if (level.kaser) {
          kaserMul += 0.02;
          if (!_kaserFastSaid && kaserMul >= 1.5) {
            _kaserFastSaid = true;
            _emit('kaser_fast', {});
          }
          if (passed % 10 == 0) {
            _kaserBurst = 2.0;
            _emit('kaser_burst', {'passed': passed});
          }
        }
        _emit('point', {'passed': passed});
        if (level.kaser) {
          // The near line is for a real squeeze past the edge of a gap, not
          // for every pipe that goes by, and never twice in a quarter minute.
          final gapTop = pipe.top;
          final gapBottom = pipe.top + pipe.gap;
          final clearance = math.min(birdY - gapTop, gapBottom - birdY);
          final tight = hitR + pipe.gap * 0.06;
          if (clearance >= 0 && clearance < tight && time - _nearSaidAt > 15) {
            _nearSaidAt = time;
            _emit('kaser_near', {});
          }
        }
        _popup(birdX + birdR * 2, birdY - birdR, '+1', Colors.white);
        if (!endless && passed >= level.pipes && !finishing) {
          // No more pipes: a finish gate comes in and the run ends by flying
          // through it, so the last pipe is not the end of the level.
          finishing = true;
          finishX = width + width * 0.30;
        }
      }
    }
  }

  bool _circleHitsRect(double cx, double cy, double r, double rx, double ry, double rw, double rh) {
    final nx = cx.clamp(rx, rx + rw);
    final ny = cy.clamp(ry, ry + rh);
    final dx = cx - nx, dy = cy - ny;
    return dx * dx + dy * dy < r * r;
  }

  void _spawnPipe() {
    final gap = level.gap * height * perk.gap;
    final minTop = height * 0.10;
    final maxTop = height - gap - height * 0.16;
    final base = minTop + rand.nextDouble() * (maxTop - minTop);
    final amp = level.moving == 0 ? 0.0 : height * (0.03 + 0.06 * level.moving);
    final hasEgg = rand.nextDouble() < (level.eggChance * perk.eggChance).clamp(0.0, 1.0);
    final side = rand.nextBool() ? -1 : 1;
    pipes.add(Pipe(
      x: width + pipeW,
      base: base,
      gap: gap,
      amp: amp,
      phase: rand.nextDouble() * math.pi * 2,
      oscSpeed: 0.7 + rand.nextDouble() * 0.6,
      hasEgg: hasEgg,
      eggY: base + gap / 2 + side * gap * 0.29,
      eggBob: rand.nextDouble() * math.pi * 2,
    ));
    if (hasEgg) totalEggs++;
  }

  void _burst(double x, double y, int n, Color color, double speed,
      {double size = 1}) {
    for (var i = 0; i < n; i++) {
      final a = rand.nextDouble() * math.pi * 2;
      final s = (0.06 + rand.nextDouble() * 0.16) * height * speed;
      particles.add(Particle(
        x: x,
        y: y,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s,
        life: 0.35 + rand.nextDouble() * 0.4,
        max: 0.75,
        color: color,
        r: height * (0.004 + rand.nextDouble() * 0.007) * size,
      ));
    }
  }

  void _popup(double x, double y, String text, Color color,
      {double scale = 1, double life = 0.9}) {
    popups.add(Popup(x: x, y: y, text: text, color: color, scale: scale, life: life));
  }

  void _die() {
    if (kHoldBird) return;
    if (phase == GamePhase.dead) return;
    phase = GamePhase.dead;
    deadTimer = 0;
    hurt = 1;
    vy = -height * 0.10;
    shake = 1;
    flash = 0.7;
    hitstop = 0.06;
    _burst(birdX, birdY, 16, character.color, 1.2);
    _emit('die', {'passed': passed, 'eggs': eggs, 'totalEggs': totalEggs});
  }

  /// The end of the tour. Everything the player has been dodging for 130
  /// levels breaks at once, and the thing they climbed toward comes up.
  /// A piece of a broken pipe: a short tilted segment thrown out of the pipe
  /// it came from, tumbling and falling.
  void _shard(double x, double y, Color color, double vx, double vy) {
    particles.add(Particle(
      x: x,
      y: y,
      vx: vx,
      vy: vy,
      life: 1.6,
      max: 1.6,
      color: color,
      r: height * 0.012,
      shard: true,
      angle: rand.nextDouble() * math.pi,
      spin: (rand.nextDouble() - 0.5) * 9,
    ));
  }

  /// Play the ending again from the start, for a player who has already
  /// finished the tour and wants to watch it once more.
  void replayFinale() {
    pipes.clear();
    particles.clear();
    popups.clear();
    passed = 0;
    finishing = false;
    startFinale();
  }

  void startFinale() {
    phase = GamePhase.cleared;
    clearTimer = 0;
    finale = true;
    finaleT = 0;
    flash = 1.0;
    shake = 0.7;
    hitstop = 0.06;
    rot = -0.18;
    vy = -height * 0.15;
    for (final p in pipes) {
      final cx = p.x + pipeW / 2;
      // The top pipe breaks off its mouth and falls away; the bottom pipe
      // breaks at its cap. Every piece is a short segment of pipe, thrown
      // outward and tumbling, so nothing is left standing in the sky.
      for (var i = 0; i < 8; i++) {
        final y = p.top + p.gap * 0.02 + i * height * 0.030;
        final dir = i.isEven ? 1.0 : -1.0;
        _shard(cx + (rand.nextDouble() - 0.5) * pipeW * 1.2, y,
            i % 3 == 0 ? theme.pipeDark : theme.pipe,
            dir * width * (0.35 + rand.nextDouble() * 0.95), -height * (0.05 + rand.nextDouble() * 0.45));
      }
      for (var i = 0; i < 8; i++) {
        final y = p.top + p.gap * 0.98 + i * height * 0.030;
        final dir = i.isEven ? -1.0 : 1.0;
        _shard(cx + (rand.nextDouble() - 0.5) * pipeW * 1.2, y,
            i % 3 == 0 ? theme.pipeDark : theme.pipe,
            dir * width * (0.35 + rand.nextDouble() * 0.95), -height * (0.02 + rand.nextDouble() * 0.22));
      }
      // A few small chunks among the long pieces.
      for (var i = 0; i < 6; i++) {
        _burst(cx + (rand.nextDouble() - 0.5) * pipeW, p.top + p.gap * (0.3 + rand.nextDouble() * 0.4),
            1, theme.pipeDark, 1.2, size: 0.55);
      }
      _burst(cx, p.top + p.gap * 0.5, 14, theme.pipeLight, 1.1, size: 0.55);
    }
    pipes.clear();
  }

  /// Verification-only: clears the level through the real clear path so the
  /// finale and the ending card can be checked in the shipped bundle.
  void debugClear() {
    if (phase == GamePhase.dead) return;
    _clear();
  }

  void _clear() {
    phase = GamePhase.cleared;
    clearTimer = 0;
    if (level.id >= kTotalLevels) {
      startFinale();
    } else {
      _miniBurst();
    }
    _emit('clear', {'passed': passed, 'eggs': eggs, 'totalEggs': totalEggs});
  }

  /// The short version of the ending that every clear gets: the pipes break
  /// where they stand, a small golden egg rises out of the break behind a
  /// short wash of light, and then the clear card arrives.
  bool miniBurst = false;
  double miniT = 0;
  Offset miniEggFrom = Offset.zero;

  /// Where the bird was when the level cleared, and whether it has already
  /// gone into the egg (once it has, it is not drawn any more).
  Offset miniBirdFrom = Offset.zero;
  bool birdInEgg = false;

  /// 0 to 1 across the egg's rise, the same curve the painter draws with.
  double get miniRise => 1 - math.pow(1 - (miniT / 0.8).clamp(0.0, 1.0), 3).toDouble();

  /// Centre of the rising egg: it leaves the break and settles at a fixed
  /// point a little above the middle of the screen, so the beat looks the same
  /// on every level instead of following wherever a pipe gap happened to be.
  /// The bird flies at this, so the two can never disagree.
  Offset get miniEggCentre {
    final r = miniRise;
    final to = Offset(width * 0.5, height * 0.40);
    return Offset(
      miniEggFrom.dx + (to.dx - miniEggFrom.dx) * r,
      miniEggFrom.dy + (to.dy - miniEggFrom.dy) * r,
    );
  }

  /// Half of the egg's height, growing as it rises.
  double get miniEggH => height * 0.19 * (0.45 + 0.55 * miniRise);

  void _miniBurst() {
    miniBurst = true;
    miniT = 0;
    birdInEgg = false;
    miniBirdFrom = Offset(birdX, birdY);
    flash = 0.85;
    shake = 0.3;
    var best = double.infinity;
    for (final p in pipes) {
      final cx = p.x + pipeW / 2;
      final d = (cx - width * 0.5).abs();
      if (d < best) {
        best = d;
        // Keep it where the player is looking: the middle of the screen, not
        // wherever a pipe happened to be when the level ended.
        miniEggFrom = Offset(cx.clamp(width * 0.30, width * 0.70), p.top + p.gap * 0.5);
      }
    }
    if (best == double.infinity) miniEggFrom = Offset(width * 0.5, height * 0.45);
    // Every pipe standing in the sky breaks, top and bottom, so the shards
    // cover the whole play area at the heights the pipes stood.
    for (final p in pipes) {
      final cx = p.x + pipeW / 2;
      for (var i = 0; i < 6; i++) {
        final top = i.isEven;
        final y = top
            ? p.top * (0.15 + 0.7 * (i ~/ 2) / 2.5)
            : p.top + p.gap + (height - p.top - p.gap) * (0.15 + 0.7 * (i ~/ 2) / 2.5);
        final dir = i.isEven ? 1.0 : -1.0;
        _shard(cx, y, i % 3 == 0 ? theme.pipeDark : theme.pipe,
            dir * width * (0.25 + rand.nextDouble() * 0.75),
            -height * (0.10 + rand.nextDouble() * 0.45));
      }
      _burst(cx, p.top + p.gap * 0.5, 3, theme.pipeLight, 1.0, size: 0.5);
    }
    // A clear can happen with only one or two pipes on screen; fill the sky
    // with the rest so the break reads across the whole frame.
    for (var i = 0; i < 14; i++) {
      final x = width * (0.08 + 0.84 * rand.nextDouble());
      final y = height * (0.10 + 0.62 * rand.nextDouble());
      _shard(x, y, i % 3 == 0 ? theme.pipeDark : theme.pipe,
          (rand.nextBool() ? 1 : -1) * width * (0.25 + rand.nextDouble() * 0.7),
          -height * (0.10 + rand.nextDouble() * 0.45));
    }
  }

  static const List<Color> _confettiColors = [
    Color(0xFFFDE047),
    Color(0xFFFFFFFF),
    Color(0xFF38BDF8),
    Color(0xFFFB923C),
    Color(0xFF34D399),
  ];

  /// Flying through the gate: a real bang, then the clear card.
  void _celebrate() {
    // The gate goes first: it bursts along its whole height, then the party
    // starts, so the finish reads as something breaking open.
    for (var i = 0; i < 30; i++) {
      _burst(finishX, rand.nextDouble() * height * 0.9, 1,
          i.isEven ? Colors.white : const Color(0xFF1F2937), 1.9, size: 1.4);
    }
    for (var i = 0; i < 8; i++) {
      _burst(
        birdX + (rand.nextDouble() - 0.5) * width * 0.5,
        birdY + (rand.nextDouble() - 0.5) * height * 0.3,
        26,
        _confettiColors[i % _confettiColors.length],
        2.0,
        size: 1.5,
      );
    }
    _popup(birdX + birdR * 2.6, birdY - birdR * 2.0, 'FINISH!',
        const Color(0xFFFDE047), scale: 1.9, life: 1.5);
    flash = 1.0;
    shake = 1.0;
    hitstop = 0.06;
    _clear();
  }
}
