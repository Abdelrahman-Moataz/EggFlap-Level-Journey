import 'dart:js_interop';

@JS('eggquestBootReady')
external void _eggquestBootReady();

/// Hands the page the "game is up" signal. Guarded: an older page without the
/// hook simply keeps its own timer.
void signalBootReady() {
  try {
    _eggquestBootReady();
  } catch (_) {
    // Page without the hook, or the call was blocked: nothing to do.
  }
}
