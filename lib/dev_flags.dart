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

  static void read() {
    allBirds = Uri.base.queryParameters['birds'] == 'all';

  }
}
