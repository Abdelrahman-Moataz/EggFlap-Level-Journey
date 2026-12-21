import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../brand.dart';
import '../game/sprites.dart';

/// A chunky, pressable game button.
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = kYellow,
    this.textColor = const Color(0xFF7C2D12),
    this.fontSize = 20,
    this.height = 56,
  });

  final String label;
  final VoidCallback onTap;
  final Color color;
  final Color textColor;
  final double fontSize;
  final double height;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final depth = _down ? 2.0 : 6.0;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        height: widget.height,
        margin: EdgeInsets.only(top: 6 - depth),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: _shade(widget.color), offset: Offset(0, depth), blurRadius: 0)],
        ),
        alignment: Alignment.center,
        child: Text(
          widget.label,
          style: TextStyle(fontFamily: 'Fredoka', fontSize: widget.fontSize, color: widget.textColor, letterSpacing: 0.5),
        ),
      ),
    );
  }

  Color _shade(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness - 0.22).clamp(0.0, 1.0)).toColor();
  }
}

/// Small round bird used in the shop and on the home screen.
/// The bird's own art, cropped from the reference sheets with its outline and
/// ground shadow already baked in, so it reads on light and dark cards alike.
class BirdAvatar extends StatelessWidget {
  const BirdAvatar({super.key, required this.color, required this.asset, this.id, this.size = 56, this.dim = false});

  final Color color;
  final String asset;

  /// Which bird this is, so the ones that keep moving at rest can breathe.
  final String? id;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: IdleBody(
        id: id,
        size: size,
        child: Opacity(
          opacity: dim ? 0.72 : 1,
          child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
        ),
      ),
    );
  }
}

/// A slow breath under a bird that is standing still.
///
/// Four birds - the dragon, Jade, Grumpy and the fluffy bat - keep their body
/// moving when nothing is happening: a small rise and fall with a tilt of
/// about a degree, so the bird reads as alive without beating its wings. Any
/// other bird is handed back exactly as it came in, so nothing else changes.
class IdleBody extends StatefulWidget {
  const IdleBody({super.key, required this.id, required this.size, required this.child});

  final String? id;
  final double size;
  final Widget child;

  @override
  State<IdleBody> createState() => _IdleBodyState();
}

class _IdleBodyState extends State<IdleBody> with SingleTickerProviderStateMixin {
  AnimationController? _breath;

  /// Each bird starts its breath somewhere else in the cycle, so a shelf of
  /// them never moves in lockstep.
  late final double _phase = ((widget.id ?? '').hashCode % 1000) / 1000;

  @override
  void initState() {
    super.initState();
    if (kIdleBirds.contains(widget.id)) {
      _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400))..repeat();
    }
  }

  @override
  void dispose() {
    _breath?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final breath = _breath;
    if (breath == null) return widget.child;
    return AnimatedBuilder(
      animation: breath,
      builder: (context, child) {
        final t = (breath.value + _phase) % 1.0;
        final a = t * 2 * math.pi;
        return Transform.translate(
          offset: Offset(math.sin(a + 0.6) * widget.size * 0.012, math.sin(a) * widget.size * 0.022),
          child: Transform.rotate(angle: math.sin(a + 1.4) * 0.022, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// The shop bird, drawn from the character's own layers so a tap makes it beat
/// its wings. Exactly two beats, then it settles and holds still.
class BirdFlapAvatar extends StatefulWidget {
  const BirdFlapAvatar({super.key, required this.id, this.size = 60, this.dim = false, this.mirror});

  final String id;
  final double size;
  final bool dim;

  /// Draw the art mirrored. The game's own painter mirrors boss art so every
  /// monster faces left, the opposite way to the birds; a card that draws the
  /// raw atlas would show the monster facing the other way. Null means "mirror
  /// it when it is a monster", so no caller has to remember.
  final bool? mirror;

  @override
  State<BirdFlapAvatar> createState() => BirdFlapAvatarState();
}

class BirdFlapAvatarState extends State<BirdFlapAvatar> with TickerProviderStateMixin {
  /// One full beat of the bird's own cycle, at roughly the in-game tempo.
  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  );

  /// The same slow breath the bird has in the game, so the ones that fly read
  /// as flying here too instead of beating their wings on the spot. He asked
  /// for the fluffy bat to move its body as if it were flying; the wings stay
  /// exactly as they are and this is the transform on top.
  AnimationController? _breath;

  /// Each bird starts its breath somewhere else in the cycle, so a shelf of
  /// them never moves in lockstep.
  late final double _phase = (widget.id.hashCode % 1000) / 1000;

  @override
  void initState() {
    super.initState();
    if (kIdleBirds.contains(widget.id)) {
      _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400))..repeat();
    }
  }

  @override
  void dispose() {
    _breath?.dispose();
    _beat.dispose();
    super.dispose();
  }

  /// Plays one flap cycle. A tap mid-beat does not restart or stack them.
  void flap() {
    if (_beat.isAnimating) return;
    _beat.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: flap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Opacity(
          opacity: widget.dim ? 0.72 : 1,
          child: _breath == null
              ? AnimatedBuilder(
                  animation: _beat,
                  builder: (context, _) => CustomPaint(
                    painter: _BirdFlapPainter(widget.id, _beat.value,
                        mirror: widget.mirror ?? kBossCreatures.contains(widget.id)),
                    size: Size.square(widget.size),
                  ),
                )
              : AnimatedBuilder(
                  animation: Listenable.merge([_beat, _breath!]),
                  builder: (context, _) {
                    final t = (_breath!.value + _phase) % 1.0;
                    final a = t * 2 * math.pi;
                    return Transform.translate(
                      offset: Offset(math.sin(a + 0.6) * widget.size * 0.012,
                          math.sin(a) * widget.size * 0.022),
                      child: Transform.rotate(
                        angle: math.sin(a + 1.4) * 0.022,
                        child: CustomPaint(
                          painter: _BirdFlapPainter(widget.id, _beat.value,
                        mirror: widget.mirror ?? kBossCreatures.contains(widget.id)),
                          size: Size.square(widget.size),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _BirdFlapPainter extends CustomPainter {
  _BirdFlapPainter(this.id, this.t, {this.mirror = false}) : ready = BirdSprites.ready(id);

  /// Monsters are drawn mirrored so they face left, the way the arena draws
  /// them. Birds are left exactly as they are.
  final bool mirror;

  /// How much of the box the bird is drawn inside: 0.90 leaves a margin on
  /// every side so a wide silhouette still sits inside its tile.
  static const double _inset = 0.90;

  final String id;

  /// Whether the art existed when this painter was made. A bird whose cycle
  /// finishes loading after the first paint must repaint, so the change in
  /// this flag is what makes shouldRepaint say yes.
  final bool ready;

  /// 0 at rest, sweeping to 1 across the whole flap cycle.
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final anim = BirdSprites.anim(id);
    if (anim == null) return;
    final n = anim.frames;
    // One pass through the cycle the bird flies with in the game, so the card
    // shows the same bird the player is about to fly.
    final i = (t * n).floor().clamp(0, n - 1);
    // The cell is cut to the art's own union box, so a bird whose wings never
    // fold in (the fluffy bat was one) fills its cell edge to edge and reads as
    // cropped against a tile. Draw every bird a little inside its box instead:
    // the row then shows whole birds with air around them, whatever the pack.
    final box = Size(size.width * _inset, size.height * _inset);
    final f = anim.fit(box);
    final dst = Rect.fromLTWH(
      (size.width - f.width) / 2,
      (size.height - f.height) / 2,
      f.width,
      f.height,
    );
    if (mirror) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawImageRect(
      anim.atlas,
      anim.rect(i),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
    if (mirror) canvas.restore();
  }

  @override
  bool shouldRepaint(_BirdFlapPainter old) =>
      old.t != t || old.id != id || old.ready != ready || old.mirror != mirror;
}

class EggIcon extends StatelessWidget {
  const EggIcon({super.key, this.size = 16});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size * 0.8,
      height: size,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.elliptical(50, 60)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFEF08A), Color(0xFFF59E0B)],
        ),
      ),
    );
  }
}

/// Egg counter pill.
class EggPill extends StatelessWidget {
  const EggPill({super.key, required this.count, this.light = true});

  final int count;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: light ? Colors.white : Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const EggIcon(size: 16),
          const SizedBox(width: 6),
          Text('$count',
              style: TextStyle(fontFamily: 'Fredoka', fontSize: 17, color: light ? const Color(0xFF92400E) : Colors.white)),
        ],
      ),
    );
  }
}

class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 14, this.color = kYellow});
  final int stars;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        return Icon(
          i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
          size: size,
          color: i < stars ? color : Colors.black.withValues(alpha: 0.15),
        );
      }),
    );
  }
}

/// The portfolio credit: this is what tells anyone playing the game where it
/// came from. It sits on the home and map screens and links to the site.
class PortfolioBadge extends StatelessWidget {
  const PortfolioBadge({super.key, this.compact = false});

  final bool compact;

  Future<void> _open() async {
    final uri = Uri.parse(kPortfolioUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _open,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: compact ? 8 : 12),
        decoration: BoxDecoration(
          gradient: kPortfolioGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 6))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 26 : 34,
              height: compact ? 26 : 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
              ),
              child: Center(
                child: Text('AM',
                    style: TextStyle(fontFamily: 'Fredoka', color: Colors.white, fontSize: compact ? 11 : 13)),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Abdelrahman Moataz',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: compact ? 12 : 14)),
                Text(
                  compact ? 'Portfolio' : 'Flutter developer · Portfolio',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: compact ? 10 : 11, letterSpacing: 0.6),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Icon(Icons.arrow_outward_rounded, color: Colors.white.withValues(alpha: 0.8), size: compact ? 16 : 18),
          ],
        ),
      ),
    );
  }
}


/// The studio credit. Kept as its own widget and driven by the constants in
/// brand.dart, so the link is a one-line change.
class LookersHubBadge extends StatelessWidget {
  const LookersHubBadge({super.key, this.compact = false, this.soft = false});

  final bool compact;

  /// The quiet version used at the bottom of home: a line of type, no card.
  final bool soft;

  Future<void> _open() async {
    await launchUrl(Uri.parse(kLookersHubUrl), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    if (soft) {
      return GestureDetector(
        onTap: _open,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.18),
                ),
                child: Center(
                  child: Text('LH',
                      style: TextStyle(
                          fontFamily: 'Fredoka',
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 8)),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                kLookersHubLabel,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(width: 5),
              Icon(Icons.arrow_outward_rounded, color: Colors.white.withValues(alpha: 0.55), size: 12),
            ],
          ),
        ),
      );
    }
    return GestureDetector(
      onTap: _open,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: compact ? 8 : 11),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F172A), Color(0xFF334155)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 12, offset: const Offset(0, 6))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 26 : 34,
              height: compact ? 26 : 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
              ),
              child: Center(
                child: Text('LH',
                    style: TextStyle(fontFamily: 'Fredoka', color: Colors.white, fontSize: compact ? 10 : 12)),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(kLookersHubName,
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: compact ? 12 : 14)),
                Text(
                  compact ? 'Studio' : 'Games, prompts and experiments',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: compact ? 10 : 11, letterSpacing: 0.6),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Icon(Icons.arrow_outward_rounded, color: Colors.white.withValues(alpha: 0.8), size: compact ? 16 : 18),
          ],
        ),
      ),
    );
  }
}
