import 'dart:async';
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
///
/// iOS is the reason this file has a gesture step at all. Safari will not run
/// an AudioContext that was made outside a real tap, so on iPhone and iPad the
/// context is created inside the first real touch, a silent one-sample buffer
/// is played to unlock it, and only then are the sounds fetched and decoded.
/// Nothing autoplays on load. If the context still will not run after that
/// touch, sound is dropped for the session rather than left half-working.
const _names = ['flap', 'point', 'egg', 'hit', 'win', 'lose', 'click', 'clear1', 'clear2', 'clear3', 'shield_break', 'kaser_01_start', 'kaser_02_first_pipe', 'kaser_03_ten', 'kaser_04_twenty', 'kaser_05_burst', 'kaser_06_egg', 'kaser_07_shield', 'kaser_08_saved', 'kaser_09_near', 'kaser_10_fast', 'kaser_11_crash', 'kaser_12_record', 'kaser_13_daily_start', 'kaser_14_daily_done'];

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

/// iOS: the context is waiting for a real touch.
bool _ios = false;
bool _armed = false;

/// Sound is off for the session because a real touch still did not start the
/// audio. This is the fallback, not the default.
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
  _ios = _isIOS();
  if (_ios) {
    // Not one line of audio before a real tap: Safari would refuse it, and a
    // context made here would sit suspended and never play.
    _installGestureUnlock();
    return;
  }
  if (!_createContext()) return;
  unawaited(_loadAll());
}

bool _createContext() {
  try {
    final ctor = globalContext.getProperty<JSFunction?>('AudioContext'.toJS) ??
        globalContext.getProperty<JSFunction?>('webkitAudioContext'.toJS);
    if (ctor == null) {
      _muted = true;
      return false;
    }
    final ctx = ctor.callAsConstructor<JSObject>();
    _ctx = ctx;
    // One gain node for the whole game, so volume lives in one place.
    final master = ctx.callMethod<JSObject>('createGain'.toJS);
    master.callMethod<JSObject>('connect'.toJS, ctx.getProperty<JSObject>('destination'.toJS));
    _master = master;
    return true;
  } catch (_) {
    _muted = true;
    return false;
  }
}

/// Listens for the first real touch, in the capture phase so it runs before
/// Flutter's own handler and the context exists by the time the game asks for
/// its first sound.
void _installGestureUnlock() {
  try {
    final doc = globalContext.getProperty<JSObject?>('document'.toJS);
    if (doc == null) return;
    void handler(JSAny? _) => _unlock();
    final fn = handler.toJS;
    for (final type in ['pointerdown', 'touchstart', 'click', 'keydown']) {
      doc.callMethod<JSAny?>('addEventListener'.toJS, type.toJS, fn, true.toJS);
    }
  } catch (_) {
    _muted = true;
  }
}

/// Creates and unlocks the context inside a real gesture, then loads the
/// sounds. Called from the gesture listener and again from the first play, so
/// either path is enough on its own.
void _unlock() {
  if (_armed || _muted) return;
  _armed = true;
  if (!_createContext()) return;
  final ctx = _ctx;
  if (ctx == null) return;
  try {
    // The classic unlock: one sample of silence, started inside the gesture.
    final buf = ctx.callMethod<JSObject>('createBuffer'.toJS, 1.toJS, 1.toJS, 22050.toJS);
    final src = ctx.callMethod<JSObject>('createBufferSource'.toJS);
    src.setProperty('buffer'.toJS, buf);
    src.callMethod<JSObject>('connect'.toJS, _master!);
    src.callMethod<JSObject?>('start'.toJS);
    ctx.callMethod<JSObject?>('resume'.toJS);
  } catch (_) {}
  unawaited(_loadAll());
  // If it is still not running a moment after a real touch, iOS is not going
  // to give this page audio: drop it for the session instead of pretending.
  Future<void>.delayed(const Duration(milliseconds: 400), () {
    final state = _ctx?.getProperty<JSString?>('state'.toJS)?.toDart;
    if (state != 'running') {
      _muted = true;
      _ctx = null;
      _master = null;
      _buffers.clear();
    }
  });
}

/// Fetches and decodes every sound, a few at a time: the short effects first,
/// then the voice lines, so one long task never lands on the first frame.
Future<void> _loadAll() async {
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
  if (_ctx == null) {
    // iOS before the first touch: this call is inside a gesture, so make the
    // context here. The buffer will not be ready for this sound, but the next
    // one plays.
    if (_ios && !_armed) _unlock();
    if (_ctx == null) return;
  }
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
