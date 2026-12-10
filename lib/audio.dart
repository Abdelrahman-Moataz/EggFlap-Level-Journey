import 'package:audioplayers/audioplayers.dart';

import 'perf.dart';

/// Tiny sound-effect player. Every sound is a small generated wav in
/// assets/sounds, so the game needs no network to make noise.
class Sfx {
  Sfx._();
  static final Sfx instance = Sfx._();

  static const _names = ['flap', 'point', 'egg', 'hit', 'win', 'lose', 'click'];
  final Map<String, AudioPlayer> _players = {};
  bool enabled = true;
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    for (final name in _names) {
      final p = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      await p.setSource(AssetSource('sounds/$name.wav'));
      _players[name] = p;
    }
  }

  Future<void> play(String name) async {
    if (!enabled || !Perf.sfx) return;
    final p = _players[name];
    if (p == null) return;
    try {
      await p.stop();
      await p.resume();
    } catch (_) {
      // Sound is a bonus, never a reason to break the game.
    }
  }
}
