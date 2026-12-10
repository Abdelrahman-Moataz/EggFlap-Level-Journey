import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Reads the long-task block that index.html installs behind ?prof=2.
/// Returns [count in the last 10 s, longest in ms, source] where source is 1
/// for a PerformanceObserver and 0 for the timer-drift fallback that Safari
/// needs, or null when the page never installed it.
List<double>? longTaskStats() {
  final v = globalContext.getProperty<JSAny?>('__eqLT'.toJS);
  if (v == null || v.isUndefinedOrNull) return null;
  final o = v as JSObject;
  final c = o.getProperty<JSAny?>('count'.toJS);
  final l = o.getProperty<JSAny?>('longest'.toJS);
  final s = o.getProperty<JSAny?>('src'.toJS);
  if (c == null || l == null || c.isUndefinedOrNull || l.isUndefinedOrNull) return null;
  final src = (s == null || s.isUndefinedOrNull) ? 0.0 : (s as JSNumber).toDartDouble;
  return [(c as JSNumber).toDartDouble, (l as JSNumber).toDartDouble, src];
}
