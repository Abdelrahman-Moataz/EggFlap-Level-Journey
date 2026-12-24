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

  /// `?level=120` opens the map at that level for this visit, so a boss deep
  /// in the tour can be looked at without playing the ninety levels before it.
  /// Like the birds, nothing is kept: the save is not written.
  static int openLevel = 0;

  /// `?bird=bird_18` flies that bird for this visit, so one bird's flap can be
  /// looked at in the real game without buying it. Nothing is kept.
  static String openBird = '';

  /// `?eggs=400` gives the visit that many eggs to spend, so a shop price or a
  /// boss pass can be looked at with money in hand. Nothing is kept.
  static int openEggs = 0;

  /// Set at build time for the unlocked copy: every bird is flyable and the
  /// purse starts full, so the whole game can be looked at without playing to
  /// it. Like the address switches, it still keeps nothing.
  static const bool kUnlockedVisit = bool.fromEnvironment('EGG_UNLOCKED_VISIT');

  static void read() {
    allBirds = kUnlockedVisit || Uri.base.queryParameters['birds'] == 'all';
    openLevel = int.tryParse(Uri.base.queryParameters['level'] ?? '') ?? 0;
    openBird = Uri.base.queryParameters['bird'] ?? '';
    openEggs = int.tryParse(Uri.base.queryParameters['eggs'] ?? '') ??
        (kUnlockedVisit ? 5000 : 0);
  }
}
