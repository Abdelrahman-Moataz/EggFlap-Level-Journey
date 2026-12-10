/// Query switches for bisecting a frame-rate problem on a real phone, where
/// there is no profiler. Every switch defaults to on, so normal play is
/// unchanged; `?fx=0`, `?bg=0`, `?hud=0`, `?eggs=0` each turn one layer off.
class Perf {
  /// Particles, trails, bursts and popups.
  static bool fx = true;

  /// The parallax scenery behind the pipes.
  static bool bg = true;

  /// The HUD text and counters on the level screen.
  static bool hud = true;

  /// The egg sprites on the pipes and the egg animation.
  static bool eggs = true;

  /// Sound effects. Off is for measuring, not for playing.
  static bool sfx = true;

  /// Split the frame into engine step and paint time in the overlay.
  static bool prof = false;

  /// Milliseconds spent in the engine step on the last frame.
  static double stepMs = 0;

  /// Milliseconds spent painting the last frame.
  static double paintMs = 0;

  static void read() {
    final q = Uri.base.queryParameters;
    fx = q['fx'] != '0';
    bg = q['bg'] != '0';
    hud = q['hud'] != '0';
    eggs = q['eggs'] != '0';
    sfx = q['sfx'] != '0';
    prof = q['prof'] == '1';
  }

  /// Short readout for the overlay, so a screenshot says which build shape it
  /// was taken from.
  static String get label =>
      'fx${fx ? 1 : 0} bg${bg ? 1 : 0} hud${hud ? 1 : 0} eggs${eggs ? 1 : 0}';
}
