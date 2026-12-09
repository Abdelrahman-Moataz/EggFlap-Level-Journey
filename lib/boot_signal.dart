/// Tells the page that the game itself is on screen, so the loading screen it
/// paints before Flutter starts can come down at the right moment.
export 'boot_signal_stub.dart'
    if (dart.library.js_interop) 'boot_signal_web.dart';
