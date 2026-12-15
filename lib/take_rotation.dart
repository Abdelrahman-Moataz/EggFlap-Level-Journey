/// Picks which take of a cue plays next.
///
/// Every cue has three takes. A counter per cue walks them 1, 2, 3, 1, ... so
/// the same take never plays twice in a row, and one cue's counter does not
/// touch another's. Kept apart from the audio code so the order can be tested
/// without a browser.
class TakeRotation {
  final Map<String, int> _turn = {};

  /// The take number to play next for [base], counting from 1.
  int next(String base, {int takes = 3}) {
    final n = (_turn[base] ?? 0) % takes;
    _turn[base] = n + 1;
    return n + 1;
  }
}
