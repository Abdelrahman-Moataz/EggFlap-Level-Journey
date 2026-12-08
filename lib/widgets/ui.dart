import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../brand.dart';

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
  const BirdAvatar({super.key, required this.color, required this.asset, this.size = 56, this.dim = false});

  final Color color;
  final String asset;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Opacity(
        opacity: dim ? 0.72 : 1,
        child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
      ),
    );
  }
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
