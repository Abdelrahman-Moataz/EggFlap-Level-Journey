import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../audio.dart';
import '../brand.dart';

/// The profile shelf: the small, quiet door at the bottom of home. Two pages
/// behind it for now - who made the game, and what it does with your data.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
                child: Row(
                  children: [
                    _RoundButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () {
                        Sfx.instance.play('click');
                        Navigator.of(context).pop();
                      },
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Profile',
                              style: TextStyle(fontFamily: 'Fredoka', fontSize: 24, color: Colors.white)),
                          Text(
                            'The game, the studio, the small print',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.85)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 26),
                  children: [
                    _Tile(
                      icon: Icons.info_rounded,
                      title: 'About',
                      subtitle: 'Who makes EggQuest',
                      onTap: () {
                        Sfx.instance.play('click');
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen()));
                      },
                    ),
                    const SizedBox(height: 12),
                    _Tile(
                      icon: Icons.shield_outlined,
                      title: 'Privacy Agreement',
                      subtitle: 'What is saved, and where it stays',
                      onTap: () {
                        Sfx.instance.play('click');
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyScreen()));
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'About',
      children: [
        const Text(
          'EggQuest (EggFlap Level Journey) is made by LookersHub.',
          style: TextStyle(fontFamily: 'Fredoka', fontSize: 20, height: 1.3, color: Colors.white),
        ),
        const SizedBox(height: 14),
        const _Body(
          'A one-tap flying game with eight birds to collect, each with its own perk. '
          'Built with Flutter, so the same build plays in a browser and on Android.',
        ),
        const SizedBox(height: 18),
        _LinkRow(
          label: 'Portfolio',
          value: kPortfolioLabel,
          url: kPortfolioUrl,
        ),
        const SizedBox(height: 10),
        _LinkRow(
          label: 'LookersHub',
          value: kLookersHubSiteUrl.replaceFirst('https://', ''),
          url: kLookersHubSiteUrl,
        ),
        const SizedBox(height: 22),
        const _Body('Made by Abdelrahman Moataz.', alpha: 0.7),
      ],
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'Privacy Agreement',
      children: const [
        _Body(
          'EggQuest keeps your progress on this device only. There is no account, '
          'no sign-in, and nothing is uploaded anywhere.',
          alpha: 1,
        ),
        SizedBox(height: 16),
        _Heading('What the game saves'),
        _Body(
          'The level you have reached, the stars you have earned, your egg balance, '
          'which birds you own and which one you are flying, your best scores for the '
          'normal, endless and daily runs, and whether sound is on.',
        ),
        SizedBox(height: 16),
        _Heading('Where it is saved'),
        _Body(
          'In this browser\'s local storage, or in the app\'s own private storage on '
          'Android. It stays inside this device and is never sent over the network.',
        ),
        SizedBox(height: 16),
        _Heading('What leaves the device'),
        _Body(
          'Nothing. The game has no server, no analytics, no ads and no tracking of any kind.',
        ),
        SizedBox(height: 16),
        _Heading('Deleting your progress'),
        _Body(
          'Clearing this site\'s data in your browser, or clearing the app\'s storage on '
          'Android, erases the save completely. It cannot be recovered, so clear it only '
          'if you mean to start over.',
        ),
        SizedBox(height: 16),
        _Heading('Links out'),
        _Body(
          'The Portfolio and LookersHub links open in your browser. Those sites are '
          'governed by their own privacy terms, not this one.',
        ),
        SizedBox(height: 16),
        _Heading('Changes'),
        _Body(
          'If the game ever starts saving to an account, this page will say so before '
          'that happens.',
        ),
        SizedBox(height: 18),
        _Body('Last updated 8 December 2026.', alpha: 0.6),
      ],
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.children});

  final String title;
  final List<Widget> children;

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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
                child: Row(
                  children: [
                    _RoundButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () {
                        Sfx.instance.play('click');
                        Navigator.of(context).pop();
                      },
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(title,
                          style: const TextStyle(fontFamily: 'Fredoka', fontSize: 24, color: Colors.white)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.text, {this.alpha = 0.88});

  final String text;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(fontSize: 13.5, height: 1.5, color: Colors.white.withValues(alpha: alpha)),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(fontFamily: 'Fredoka', fontSize: 15, color: Colors.white),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.label, required this.value, required this.url});

  final String label;
  final String value;
  final String url;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Sfx.instance.play('click');
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(fontFamily: 'Fredoka', fontSize: 14, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.8))),
                ],
              ),
            ),
            Icon(Icons.arrow_outward_rounded, color: Colors.white.withValues(alpha: 0.85), size: 18),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: const Color(0xFF0369A1)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontFamily: 'Fredoka', fontSize: 16, color: Color(0xFF0F172A))),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          ],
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
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
