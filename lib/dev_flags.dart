/// Switches that open the game up for a look, read from the page's own address.
///
/// They exist so a change can be judged with the real game around it - the real
/// map, the real pipes, the real birds - instead of a gallery of pictures. Off
/// unless the address asks for them, so an ordinary visit is untouched.
class DevFlags {
  /// `?birds=all` lets every bird be flown for this visit: the aviary shows all
  /// fifteen as owned and any of them can be picked and flown.
  ///
  /// Nothing about it is kept. The save file is never written with a bird that
  /// was only borrowed, so the next ordinary visit opens on the bird that was
  /// really chosen, and a bird is only ever granted by buying it.
  static bool allBirds = false;

  /// `?cand=1` or `?cand=2` puts one of the two candidate drawings in slot
  /// bird_12 for this visit, so the fluffy bat's replacement can be judged in
  /// the real aviary row at the real tile size before either one is chosen.
  /// Off unless asked for; an ordinary visit still loads the bird that shipped.
  static int? candidate;

  static void read() {
    allBirds = Uri.base.queryParameters['birds'] == 'all';
    candidate = int.tryParse(Uri.base.queryParameters['cand'] ?? '');
  }
}
