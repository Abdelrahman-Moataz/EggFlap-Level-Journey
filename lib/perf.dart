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

  /// Draw anything at all. ?draw=0 leaves the level running and painting
  /// nothing, so a frame can be timed with no drawing in it.
  static bool draw = true;

  /// Count the canvas operations of each frame and print the tally on the
  /// overlay, and draw the ground band from a bitmap instead of re-drawing its
  /// stripes and pebbles every frame. Off by default.
  static bool opt2 = false;

  /// Profiling level for the overlay: 0 off, 1 splits the frame into engine
  /// step and paint time, 2 also prints the framework's own build and raster
  /// durations and the browser's count of long main-thread tasks.
  static int prof = 0;

  /// Milliseconds spent in the engine step on the last frame.
  static double stepMs = 0;

  /// Milliseconds spent painting the last frame.
  static double paintMs = 0;

  /// What the framework says the last frame spent building widgets and
  /// rasterising it. Only filled in at profiling level 2.
  static double buildMs = 0;
  static double rasterMs = 0;

  static void read() {
    final q = Uri.base.queryParameters;
    fx = q['fx'] != '0';
    bg = q['bg'] != '0';
    hud = q['hud'] != '0';
    eggs = q['eggs'] != '0';
    sfx = q['sfx'] != '0';
    draw = q['draw'] != '0';
    opt2 = q['opt2'] == '1';
    prof = int.tryParse(q['prof'] ?? '') ?? 0;
  }

  /// Short readout for the overlay, so a screenshot says which build shape it
  /// was taken from.
  static String get label =>
      'fx${fx ? 1 : 0} bg${bg ? 1 : 0} hud${hud ? 1 : 0} eggs${eggs ? 1 : 0}';
}
