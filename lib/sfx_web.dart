import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Sound on the web, through one AudioContext for the whole session.
///
/// The audioplayers path this replaces stopped and resumed an AudioPlayer on
/// every game event, and iOS Safari charges a couple of hundred milliseconds
/// of native work for that - invisible to every timer in the app. Here the
/// context is created once, the sounds are decoded once, and a game event only
/// creates a BufferSource, points it at an already-decoded buffer and starts
/// it. Nothing is ever stopped, resumed or re-fetched after the first gesture.
const _names = ['flap', 'point', 'egg', 'hit', 'win', 'lose', 'click', 'kaser_01_start', 'kaser_02_first_pipe', 'kaser_03_ten', 'kaser_04_twenty', 'kaser_05_burst', 'kaser_06_egg', 'kaser_07_shield', 'kaser_08_saved', 'kaser_09_near', 'kaser_10_fast', 'kaser_11_crash', 'kaser_12_record', 'kaser_13_daily_start', 'kaser_14_daily_done'];

/// The Kaser Hawa voice lines arrived as mp3; everything else is a wav.
///
/// The doubled `assets/` is not a typo: the web build serves the bundle under
/// `assets/`, and the sounds live in the project's own `assets/sounds`. Asking
/// for `assets/sounds/...` fetched a 404 on every sound, every session, which
/// is why the web build had no sound at all on any platform.
String _file(String name) =>
    name.startsWith('kaser_')
        ? 'assets/assets/sounds/$name.mp3'
        : 'assets/assets/sounds/$name.wav';

JSObject? _ctx;
JSObject? _master;
final Map<String, JSObject> _buffers = {};
bool _started = false;

/// True on iPhone and iPad, where the game makes no sound at all.
///
/// Safari will not start an AudioContext outside a real tap, suspends it when
/// the tab is backgrounded, and on iOS the phone's own silent switch mutes the
/// page with nothing in the app able to see it. Half-working sound reads as a
/// bug, so on iOS nothing is created, nothing is fetched and nothing is
/// decoded: the game is silent on purpose.
bool _muted = false;

bool sfxPlatformMuted() => _muted;

bool _isIOS() {
  try {
    final nav = globalContext.getProperty<JSObject?>('navigator'.toJS);
    if (nav == null) return false;
    final ua = nav.getProperty<JSString?>('userAgent'.toJS)?.toDart ?? '';
    if (ua.contains('iPhone') || ua.contains('iPad') || ua.contains('iPod')) {
      return true;
    }
    // iPadOS 13 and later report a desktop Safari user agent; the touch count
    // is what still tells it apart from a Mac.
    final plat = nav.getProperty<JSString?>('platform'.toJS)?.toDart ?? '';
    final touches = nav.getProperty<JSNumber?>('maxTouchPoints'.toJS)?.toDartInt ?? 0;
    return plat == 'MacIntel' && touches > 1;
  } catch (_) {
    return false;
  }
}

Future<void> sfxInit() async {
  if (_started) return;
  _started = true;
  if (_isIOS()) {
    _muted = true;
    return;
  }
  final ctor = globalContext.getProperty<JSFunction?>('AudioContext'.toJS) ??
      globalContext.getProperty<JSFunction?>('webkitAudioContext'.toJS);
  if (ctor == null) return;
  final ctx = ctor.callAsConstructor<JSObject>();
  _ctx = ctx;
  // One gain node for the whole game, so volume lives in one place.
  _master = ctx.callMethod<JSObject>('createGain'.toJS);
  _master!.callMethod<JSObject>('connect'.toJS, ctx.getProperty<JSObject>('destination'.toJS));
  // Decoded a few at a time, the short effects before the voice lines: firing
  // all twenty-one fetches and decodes at once was one long task on the main
  // thread right when the first screen was trying to draw.
  final wavs = _names.where((n) => !n.startsWith('kaser_')).toList();
  final voices = _names.where((n) => n.startsWith('kaser_')).toList();
  for (final group in [wavs, voices]) {
    for (var i = 0; i < group.length; i++) {
      _load(group[i]);
      if (i % 3 == 2) await Future<void>.delayed(const Duration(milliseconds: 40));
    }
  }
}

Future<void> _load(String name) async {
  final ctx = _ctx;
  if (ctx == null) return;
  try {
    final url = _file(name);
    final fetch = globalContext.getProperty<JSFunction?>('fetch'.toJS);
    if (fetch == null) return;
    final respFuture = fetch.callAsFunction(globalContext, url.toJS) as JSPromise<JSAny?>;
    final resp = await respFuture.toDart;
    final abFuture =
        (resp as JSObject).callMethod<JSPromise<JSAny?>>('arrayBuffer'.toJS);
    final ab = await abFuture.toDart;
    final bufFuture = ctx.callMethod<JSPromise<JSAny?>>('decodeAudioData'.toJS, ab);
    final buf = await bufFuture.toDart;
    _buffers[name] = buf as JSObject;
  } catch (_) {
    // A missing sound is a silence, never a crash.
  }
}

void sfxPlay(String name) {
  if (_muted) return;
  final ctx = _ctx;
  final master = _master;
  final buf = _buffers[name];
  if (ctx == null || master == null || buf == null) return;
  // A context is suspended until a gesture resumes it. This runs inside the
  // tap that caused the sound, so it is the gesture; once running the state
  // read is a JS property and nothing is resumed again.
  if (ctx.getProperty<JSString?>('state'.toJS)?.toDart != 'running') {
    ctx.callMethod<JSObject?>('resume'.toJS);
  }
  try {
    final src = ctx.callMethod<JSObject>('createBufferSource'.toJS);
    src.setProperty('buffer'.toJS, buf);
    src.callMethod<JSObject>('connect'.toJS, master);
    src.callMethod<JSObject?>('start'.toJS);
  } catch (_) {}
}
