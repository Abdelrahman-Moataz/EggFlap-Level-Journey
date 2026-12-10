import 'perf.dart';
import 'sfx_io.dart' if (dart.library.js_interop) 'sfx_web.dart' as impl;

/// Tiny sound-effect player. Every sound is a small generated wav in
/// assets/sounds, so the game needs no network to make noise. The web build
/// uses Web Audio (one context, decoded buffers, one BufferSource per event);
/// the mobile builds use audioplayers. See sfx_web.dart for why.
class Sfx {
  Sfx._();
  static final Sfx instance = Sfx._();

  bool enabled = true;

  Future<void> init() => impl.sfxInit();

  Future<void> play(String name) async {
    if (!enabled || !Perf.sfx) return;
    impl.sfxPlay(name);
  }
}
