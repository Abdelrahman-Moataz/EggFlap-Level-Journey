import 'package:flutter/material.dart';
import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../models.dart';
import '../widgets/ui.dart';
import 'monsters_list.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  /// 0 is the birds, 1 is the monsters. One screen, two tabs, so the roster
  /// and the monsters he has met live behind the same door.
  int _tab = 0;

  AppState get state => widget.state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5EC8F8), Color(0xFF38BDF8), kSkyBottom, Color(0xFF0369A1)],
            stops: [0, 0.3, 0.66, 1],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: state,
            builder: (context, _) {
              final save = state.save;
              final flying = characterById(state.flyingBird);
              final owned = kCharacters.where((c) => state.owns(c.id)).length;
              final locked = kCharacters.where((c) => !state.owns(c.id)).toList()
                ..sort((a, b) => a.price.compareTo(b.price));
              final hero = locked.isEmpty ? flying : locked.first;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
                    child: Row(
                      children: [
                        _RoundButton(
                          icon: Icons.arrow_back_rounded,
                          onTap: () {
                            Sfx.instance.playCycle('click');
                            Navigator.of(context).pop();
                          },
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_tab == 0 ? 'The Aviary' : 'The Monsters',
                                  style: const TextStyle(fontFamily: 'Fredoka', fontSize: 24, color: Colors.white)),
                              Text(
                                _tab == 0
                                    ? '$owned of ${kCharacters.length} birds in your nest'
                                    : 'Every monster on the tour',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.85)),
                              ),
                            ],
                          ),
                        ),
                        EggPill(count: save.eggs),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Row(
                      children: [
                        _TabPill(label: 'BIRDS', on: _tab == 0, onTap: () {
                          Sfx.instance.playCycle('click');
                          setState(() => _tab = 0);
                        }),
                        const SizedBox(width: 8),
                        _TabPill(label: 'MONSTERS', on: _tab == 1, onTap: () {
                          Sfx.instance.playCycle('click');
                          setState(() => _tab = 1);
                        }),
                      ],
                    ),
                  ),
                  if (_tab == 1)
                    Expanded(child: MonstersList(state: state))
                  else
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
                      children: [
                        _HeroCard(
                          character: hero,
                          isNext: locked.isNotEmpty,
                          eggs: save.eggs,
                          onTap: locked.isNotEmpty && save.eggs >= hero.price
                              ? () {
                                  Sfx.instance.playCycle('click');
                                  state.buy(hero);
                                }
                              : null,
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Text(
                              'THE ROOST',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.2,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Container(height: 1, color: Colors.white.withValues(alpha: 0.22))),
                          ],
                        ),
                        const SizedBox(height: 10),
                        for (final c in kCharacters) _ShopCard(character: c, state: state),
                        const SizedBox(height: 6),
                        Text(
                          'Clear levels, daily runs and endless mode to earn eggs.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.8)),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.22),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}

/// The bird on deck: the next one to unlock, with how close the player is.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.character, required this.isNext, required this.eggs, this.onTap});

  final CharacterData character;
  final bool isNext;
  final int eggs;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final progress = character.price == 0 ? 1.0 : (eggs / character.price).clamp(0.0, 1.0);
    final card = Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(character.color, Colors.white, 0.30)!, character.color],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 2),
        boxShadow: [
          BoxShadow(color: character.color.withValues(alpha: 0.45), offset: const Offset(0, 10), blurRadius: 24),
          BoxShadow(color: Colors.black.withValues(alpha: 0.12), offset: const Offset(0, 4), blurRadius: 10),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BirdAvatar(color: character.color, asset: character.asset, id: character.id, size: 104),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0x59000000), borderRadius: BorderRadius.circular(999)),
                      child: Text(
                        isNext ? (eggs >= character.price ? 'READY TO BUY' : 'NEXT BIRD') : 'IN THE AIR',
                        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: Colors.white),
                      ),
                    ),
                    const Spacer(),
                    if (isNext) ...[
                      const EggIcon(size: 13),
                      const SizedBox(width: 4),
                      Text('${character.price}',
                          style: const TextStyle(fontFamily: 'Fredoka', fontSize: 14, color: Colors.white)),
                    ],
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  character.name,
                  style: const TextStyle(fontFamily: 'Fredoka', fontSize: 26, color: Colors.white, height: 1.05),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(_perkIcon(character.perkKey), size: 13, color: Colors.white.withValues(alpha: 0.9)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        character.perk,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.92)),
                      ),
                    ),
                  ],
                ),
                if (isNext) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 7,
                      color: const Color(0x40000000),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: progress,
                        child: Container(color: const Color(0xFFFFF3C4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    eggs >= character.price ? 'You have $eggs eggs · tap the price below' : '$eggs / ${character.price} eggs',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.9)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return GestureDetector(onTap: onTap, child: card);
  }
}

class _ShopCard extends StatefulWidget {
  const _ShopCard({required this.character, required this.state});

  final CharacterData character;
  final AppState state;

  @override
  State<_ShopCard> createState() => _ShopCardState();
}

class _ShopCardState extends State<_ShopCard> {
  /// Tapping the card beats the bird's wings twice.
  final GlobalKey<BirdFlapAvatarState> _bird = GlobalKey<BirdFlapAvatarState>();

  @override
  Widget build(BuildContext context) {
    final character = widget.character;
    final state = widget.state;
    final owned = state.owns(character.id);
    final selected = state.flyingBird == character.id;
    final canBuy = state.canBuy(character);
    final eggs = state.save.eggs;

    Widget action;
    if (selected) {
      action = const _Tag(label: 'IN THE AIR', color: Color(0xFF22C55E), icon: Icons.check_rounded);
    } else if (owned) {
      action = _Tag(
        label: 'SELECT',
        color: Colors.white,
        textColor: const Color(0xFF0369A1),
        border: const Color(0xFF7DD3FC),
        onTap: () {
          Sfx.instance.playCycle('click');
          state.select(character);
        },
      );
    } else {
      action = _Tag(
        label: '${character.price}',
        color: canBuy ? kYellow : const Color(0xFFE2E8F0),
        textColor: canBuy ? const Color(0xFF7C2D12) : const Color(0xFF64748B),
        egg: true,
        locked: !canBuy,
        onTap: () {
          Sfx.instance.playCycle('click');
          if (canBuy) state.buy(character);
        },
      );
    }

    final progress = character.price == 0 ? 1.0 : (eggs / character.price).clamp(0.0, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _bird.currentState?.flap(),
      child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: selected ? Border.all(color: const Color(0xFF22C55E), width: 2.5) : null,
        boxShadow: [
          BoxShadow(color: const Color(0x26024A6B), offset: const Offset(0, 5), blurRadius: 0),
          BoxShadow(color: Colors.black.withValues(alpha: 0.10), offset: const Offset(0, 7), blurRadius: 12),
        ],
      ),
      child: Row(
        children: [
          _ArtBadge(birdKey: _bird, id: character.id, color: character.color, dim: !owned, label: character.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(character.name, style: const TextStyle(fontFamily: 'Fredoka', fontSize: 18, color: kInk)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(_perkIcon(character.perkKey), size: 12, color: const Color(0xFF94A3B8)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        character.perk,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
                if (!owned && !canBuy) ...[
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 5,
                      color: const Color(0xFFE2E8F0),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: progress,
                        child: Container(color: kYellow),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text('$eggs / ${character.price} eggs',
                      style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF94A3B8))),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          action,
        ],
      ),
      ),
    );
  }
}

class _ArtBadge extends StatelessWidget {
  const _ArtBadge({required this.birdKey, required this.id, required this.color, required this.dim, required this.label});

  final GlobalKey<BirdFlapAvatarState> birdKey;
  final String id;
  final Color color;
  final bool dim;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      image: true,
      child: Container(
      width: 64,
      height: 64,
      // Nothing may spill out of a tile: a bird drawn past its box used to
      // overlap the card on some devices, so the badge clips its own art.
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: dim ? 0.10 : 0.20), color.withValues(alpha: dim ? 0.04 : 0.08)],
        ),
      ),
      child: Center(
        child: IdleBody(
          id: id,
          size: 60,
          child: BirdFlapAvatar(key: birdKey, id: id, size: 60, dim: dim),
        ),
      ),
    ));
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.color,
    this.textColor = Colors.white,
    this.egg = false,
    this.locked = false,
    this.icon,
    this.border,
    this.onTap,
  });

  final String label;
  final Color color;
  final Color textColor;
  final bool egg;
  final bool locked;
  final IconData? icon;
  final Color? border;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tag = Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: border == null ? null : Border.all(color: border!, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (egg) ...[
            locked ? Icon(Icons.lock_rounded, size: 13, color: textColor) : const EggIcon(size: 14),
            const SizedBox(width: 5),
          ],
          if (icon != null) ...[Icon(icon, size: 14, color: textColor), const SizedBox(width: 5)],
          Text(label, style: TextStyle(fontFamily: 'Fredoka', fontSize: 13, letterSpacing: 0.4, color: textColor)),
        ],
      ),
    );
    if (onTap == null) return tag;
    return GestureDetector(onTap: onTap, child: tag);
  }
}

IconData _perkIcon(String key) {
  switch (key) {
    case 'slowfall':
      return Icons.air_rounded;
    case 'strongflap':
      return Icons.bolt_rounded;
    case 'magnet':
      return Icons.filter_center_focus_rounded;
    case 'small':
      return Icons.compress_rounded;
    case 'glide':
      return Icons.trending_down_rounded;
    case 'blaze':
      return Icons.local_fire_department_rounded;
    case 'reach':
      return Icons.ads_click_rounded;
    case 'drift':
      return Icons.slow_motion_video_rounded;
    case 'shield':
      return Icons.shield_rounded;
    case 'gold':
      return Icons.savings_rounded;
    case 'combo':
      return Icons.timeline_rounded;
    case 'eggchance':
      return Icons.egg_alt_rounded;
    case 'gap':
      return Icons.open_in_full_rounded;
    case 'terminal':
      return Icons.vertical_align_bottom_rounded;
    case 'softstart':
      return Icons.ac_unit_rounded;
    case 'spacing':
      return Icons.space_bar_rounded;
    case 'streak':
      return Icons.looks_5_rounded;
    case 'sprint':
      return Icons.directions_run_rounded;
    default:
      return Icons.balance_rounded;
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: on ? Colors.white : Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            color: on ? const Color(0xFF0369A1) : Colors.white,
          ),
        ),
      ),
    );
  }
}
