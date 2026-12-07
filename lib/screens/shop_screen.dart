import 'package:flutter/material.dart';
import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../models.dart';
import '../widgets/ui.dart';

class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF38BDF8), kSkyBottom, Color(0xFF0284C7)],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: state,
            builder: (context, _) {
              final save = state.save;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        ),
                        const Expanded(
                          child: Text('The Aviary',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: 'Fredoka', fontSize: 22, color: Colors.white)),
                        ),
                        EggPill(count: save.eggs),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      children: [
                        for (final c in kCharacters) _ShopCard(character: c, state: state),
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

class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.character, required this.state});

  final CharacterData character;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final owned = state.owns(character.id);
    final selected = state.save.selected == character.id;
    final canBuy = state.canBuy(character);

    Widget action;
    if (selected) {
      action = const _Tag(label: 'FLYING', color: Color(0xFF22C55E));
    } else if (owned) {
      action = GestureDetector(
        onTap: () {
          Sfx.instance.play('click');
          state.select(character);
        },
        child: const _Tag(label: 'SELECT', color: kSkyBottom),
      );
    } else {
      action = GestureDetector(
        onTap: () {
          Sfx.instance.play('click');
          if (canBuy) state.buy(character);
        },
        child: _Tag(
          label: '${character.price}',
          color: canBuy ? kYellow : const Color(0xFFE2E8F0),
          textColor: canBuy ? const Color(0xFF7C2D12) : const Color(0xFF64748B),
          egg: true,
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: selected ? Border.all(color: kYellow, width: 3) : null,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), offset: const Offset(0, 4), blurRadius: 10)],
      ),
      child: Row(
        children: [
          BirdAvatar(color: character.color, size: 50),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(character.name, style: const TextStyle(fontFamily: 'Fredoka', fontSize: 18, color: kInk)),
                Text(character.perk, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
              ],
            ),
          ),
          action,
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color, this.textColor = Colors.white, this.egg = false});

  final String label;
  final Color color;
  final Color textColor;
  final bool egg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (egg) ...[const EggIcon(size: 14), const SizedBox(width: 6)],
          Text(label, style: TextStyle(fontFamily: 'Fredoka', fontSize: 14, color: textColor)),
        ],
      ),
    );
  }
}
