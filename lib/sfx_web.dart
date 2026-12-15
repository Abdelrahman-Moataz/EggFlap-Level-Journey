import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'audio.dart';
import 'perf.dart';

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
const _names = ['flap1', 'flap2', 'flap3', 'click1', 'click2', 'click3', 'point1', 'point2', 'point3', 'hit1', 'hit2', 'hit3', 'lose1', 'lose2', 'lose3', 'win1', 'win2', 'win3', 'shield_on1', 'shield_on2', 'shield_on3', 'shield_break1', 'shield_break2', 'shield_break3', 'clear1', 'clear2', 'clear3', 'egg1', 'egg2', 'egg3', 'kaser_01_start_1', 'kaser_01_start_2', 'kaser_01_start_3', 'kaser_02_first_pipe_1', 'kaser_02_first_pipe_2', 'kaser_02_first_pipe_3', 'kaser_03_ten_1', 'kaser_03_ten_2', 'kaser_03_ten_3', 'kaser_04_twenty_1', 'kaser_04_twenty_2', 'kaser_04_twenty_3', 'kaser_05_burst_1', 'kaser_05_burst_2', 'kaser_05_burst_3', 'kaser_06_egg_1', 'kaser_06_egg_2', 'kaser_06_egg_3', 'kaser_07_shield_1', 'kaser_07_shield_2', 'kaser_07_shield_3', 'kaser_08_saved_1', 'kaser_08_saved_2', 'kaser_08_saved_3', 'kaser_09_near_1', 'kaser_09_near_2', 'kaser_09_near_3', 'kaser_10_fast_1', 'kaser_10_fast_2', 'kaser_10_fast_3', 'kaser_11_crash_1', 'kaser_11_crash_2', 'kaser_11_crash_3', 'kaser_12_record_1', 'kaser_12_record_2', 'kaser_12_record_3', 'kaser_13_daily_start_1', 'kaser_13_daily_start_2', 'kaser_13_daily_start_3', 'kaser_14_daily_done_1', 'kaser_14_daily_done_2', 'kaser_14_daily_done_3'];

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

/// What the audio is actually doing, for the ?audio=1 readout. Safari gives no
/// console on a phone, so the state has to be visible on the screen.
int _decoded = 0;
int _starts = 0;
bool _createdInGesture = false;
bool _activationAtCreate = false;
String _ctorUsed = '-';
String _lastError = '';
int _resumes = 0;
String _stateAfterUnlock = '-';

bool sfxPlatformMuted() => _muted;

String sfxDebug() {
  final state = _ctx?.getProperty<JSString?>('state'.toJS)?.toDart ?? 'none';
  final buf = StringBuffer()
    ..writeln('audio ${_ios ? 'iOS' : 'other'} ctor=$_ctorUsed')
    ..writeln('state=$state armed=$_armed muted=$_muted')
    ..writeln('gesture=$_createdInGesture activation=$_activationAtCreate')
    ..writeln('decoded=$_decoded/${_names.length} started=$_starts')
    ..writeln('resumes=$_resumes after=$_stateAfterUnlock')
    ..write('enabled=${Sfx.instance.enabled} perf=${Perf.sfx}');
  if (_lastError.isNotEmpty) buf.write('\nerr=$_lastError');
  return buf.toString();
}

bool _userActive() {
  try {
    final nav = globalContext.getProperty<JSObject?>('navigator'.toJS);
    final ua = nav?.getProperty<JSObject?>('userActivation'.toJS);
    return ua?.getProperty<JSBoolean?>('isActive'.toJS)?.toDart ?? false;
  } catch (_) {
    return false;
  }
}

/// The build the page is actually serving, read from version.json. The label
/// in brand.dart is a constant that has to be bumped by hand and went stale;
/// this one cannot.
String _buildId = '';
String sfxBuildId() => _buildId;

Future<void> sfxLoadBuildId() async {
  try {
    final fetch = globalContext.getProperty<JSFunction?>('fetch'.toJS);
    if (fetch == null) return;
    final resp = await (fetch.callAsFunction(globalContext, 'version.json?v=0'.toJS) as JSPromise<JSAny?>).toDart;
    final txt = await ((resp as JSObject).callMethod<JSPromise<JSAny?>>('text'.toJS)).toDart;
    final body = (txt as JSString).toDart;
    final i = body.indexOf('"id"');
    if (i < 0) return;
    final start = body.indexOf('"', body.indexOf(':', i)) + 1;
    final end = body.indexOf('"', start);
    if (start > 0 && end > start) _buildId = body.substring(start, end);
  } catch (_) {
    // A missing version.json costs the readout its build id, nothing else.
  }
}

String _state() => _ctx?.getProperty<JSString?>('state'.toJS)?.toDart ?? 'none';

/// WebKit only resumes from inside a real gesture, and only a promise tells you
/// when it took. Called from the gesture handler and from every play.
void _resumeInGesture() {
  final ctx = _ctx;
  if (ctx == null) return;
  _resumes++;
  try {
    final r = ctx.callMethod<JSAny?>('resume'.toJS);
    if (r != null && r.typeofEquals('object') && (r as JSObject).has('then')) {
      (r as JSPromise<JSAny?>).toDart.then((_) {
        _stateAfterUnlock = _state();
      }, onError: (Object e) {
        _lastError = 'resume: $e';
      });
    }
  } catch (e) {
    _lastError = 'resume: $e';
  }
}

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
  unawaited(sfxLoadBuildId());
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
    // Older iOS only has the prefixed name, and some builds have both.
    var ctor = globalContext.getProperty<JSFunction?>('AudioContext'.toJS);
    _ctorUsed = 'AudioContext';
    if (ctor == null) {
      ctor = globalContext.getProperty<JSFunction?>('webkitAudioContext'.toJS);
      _ctorUsed = 'webkitAudioContext';
    }
    if (ctor == null) {
      _muted = true;
      _ctorUsed = 'none';
      _lastError = 'no AudioContext constructor';
      return false;
    }
    final ctx = ctor.callAsConstructor<JSObject>();
    _ctx = ctx;
    // One gain node for the whole game, so volume lives in one place.
    final master = ctx.callMethod<JSObject>('createGain'.toJS);
    master.callMethod<JSObject>('connect'.toJS, ctx.getProperty<JSObject>('destination'.toJS));
    _master = master;
    return true;
  } catch (e) {
    _muted = true;
    _lastError = 'ctor: $e';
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
    void handler(JSAny? _) => _onGesture();
    final fn = handler.toJS;
    for (final type in ['pointerdown', 'touchstart', 'click', 'keydown']) {
      doc.callMethod<JSAny?>('addEventListener'.toJS, type.toJS, fn, true.toJS);
    }
  } catch (_) {
    _muted = true;
  }
}

/// Every real touch lands here. The first one builds and unlocks the context;
/// later ones only matter when iOS has suspended it (backgrounding, a call),
/// because a suspended context can only be resumed from a gesture.
void _onGesture() {
  if (_muted) return;
  if (!_armed) {
    _unlock();
    return;
  }
  // iOS suspends the context when the page goes to the background, on a call
  // or when the phone locks. Only a gesture can bring it back, so every touch
  // checks and retries instead of trusting the first unlock.
  if (_state() != 'running') _resumeInGesture();
}

/// Creates and unlocks the context inside a real gesture, then loads the
/// sounds. Called from the gesture listener and again from the first play, so
/// either path is enough on its own.
void _unlock() {
  if (_armed || _muted) return;
  _armed = true;
  _activationAtCreate = _userActive();
  if (!_createContext()) return;
  _createdInGesture = _userActive();
  final ctx = _ctx;
  if (ctx == null) return;
  // Resume first, then play the unlock sample, both still inside this gesture.
  // A source started on a suspended context is queued by WebKit and dropped
  // often enough that the order matters.
  _resumeInGesture();
  try {
    final buf = ctx.callMethod<JSObject>('createBuffer'.toJS, 1.toJS, 1.toJS, 22050.toJS);
    final src = ctx.callMethod<JSObject>('createBufferSource'.toJS);
    src.setProperty('buffer'.toJS, buf);
    src.callMethod<JSObject>('connect'.toJS, _master!);
    src.callMethod<JSObject?>('start'.toJS);
  } catch (e) {
    _lastError = 'unlock: $e';
  }
  _stateAfterUnlock = _state();
  // Nothing here ever tears the context down. A context that is not running
  // yet is retried on the next touch; killing it was how one slow unlock
  // silenced the whole session.
  unawaited(_loadAll());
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
    final buf = await _decode(ctx, ab as JSObject);
    if (buf == null) return;
    _buffers[name] = buf;
    _decoded++;
  } catch (e) {
    // A missing sound is a silence, never a crash, but the readout keeps it.
    _lastError = '$name: $e';
  }
}

/// iOS needs a real decode before a source will make a sound. Safari 14 and
/// later return a promise; older WebKit returns nothing and wants callbacks,
/// so both forms are here.
Future<JSObject?> _decode(JSObject ctx, JSObject ab) {
  final res = ctx.callMethod<JSAny?>('decodeAudioData'.toJS, ab);
  if (res != null && res.typeofEquals('object') && (res as JSObject).has('then')) {
    return (res as JSPromise<JSAny?>).toDart.then((v) => v as JSObject?);
  }
  final done = Completer<JSObject?>();
  void ok(JSAny? b) {
    if (!done.isCompleted) done.complete(b as JSObject?);
  }

  void bad(JSAny? e) {
    if (!done.isCompleted) done.completeError(StateError('decodeAudioData failed'));
  }

  ctx.callMethod<JSAny?>('decodeAudioData'.toJS, ab, ok.toJS, bad.toJS);
  return done.future;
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
  // A take that failed to decode falls back to its siblings rather than going
  // silent, so one bad file costs a variation, not a line.
  final buf = _buffers[name] ??
      _buffers[name.replaceFirst(RegExp(r'_[123]$'), '_1')] ??
      _buffers[name.replaceFirst(RegExp(r'_[123]$'), '_2')];
  if (ctx == null || master == null || buf == null) return;
  // A context is suspended until a gesture resumes it. This runs inside the
  // tap that caused the sound, so it is the gesture; once running the state
  // read is a JS property and nothing is resumed again.
  if (_state() != 'running') _resumeInGesture();
  try {
    final src = ctx.callMethod<JSObject>('createBufferSource'.toJS);
    src.setProperty('buffer'.toJS, buf);
    src.callMethod<JSObject>('connect'.toJS, master);
    src.callMethod<JSObject?>('start'.toJS);
    _starts++;
  } catch (e) {
    _lastError = 'start $name: $e';
  }
}
