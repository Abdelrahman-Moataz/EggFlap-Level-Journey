import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

import 'brand.dart';

import 'cloud.dart';

/// Everything the player keeps between sessions.
/// Stored as one JSON string in shared_preferences (localStorage on web).
class SaveGame {
  SaveGame({
    this.name = 'Egg Pilot',
    this.photo,
    this.eggs = 0,
    this.unlocked = const ['bird_1'],
    this.selected = 'bird_1',
    this.highestLevel = 1,
    this.stars = const {},
    this.best = const {},
    this.endlessBest = 0,
    this.dailyBest = const {},
    this.kaserBest = const {},
    this.kaserDone,
    this.lastDaily,
    this.sound = true,
    this.seenTutorial = false,
    this.totalRuns = 0,
    this.freeSkips = 1,
    this.skipAwards = 0,
    this.gameLevels = const {'racer': 1, 'puzzle': 1, 'sort': 1},
    this.roundsSpent = 0,
    this.bossesBeaten = const [],
    this.bossesLost = const [],
    this.bossesPassed = const [],
  });

  String name;

  /// The player's own picture, as base64 JPEG/PNG bytes, or null when they
  /// never set one. It rides in the save so it follows the account to another
  /// device without a storage bucket of its own.
  String? photo;
  int eggs;
  List<String> unlocked;
  String selected;
  int highestLevel;
  Map<int, int> stars; // level id -> 0..3
  Map<int, int> best; // level id -> best pipes
  int endlessBest;
  Map<String, int> dailyBest; // date -> pipes
  Map<String, int> kaserBest; // date -> pipes, Daily Kaser Hwa
  String? kaserDone; // the day the 25-egg target was met
  String? lastDaily;
  bool sound;
  bool seenTutorial;
  int totalRuns;

  /// Free pipe skips in hand, and how many level-milestone awards have been
  /// granted so far (so a milestone is never paid twice).
  int freeSkips;
  int skipAwards;

  /// Each side game's own level, and how many rounds have been spent on wins.
  Map<String, int> gameLevels;
  int roundsSpent;

  /// Boss levels already beaten, so a boss is not re-fought for progress.
  List<int> bossesBeaten;
  /// Bosses he has actually lost at least once.
  List<int> bossesLost;
  /// Boss levels he has paid the pass on. A pass is charged once per level and
  /// does not count as a win, so the monster stays unbeaten.
  List<int> bossesPassed;

  static const _key = 'eggquest.save.v2';

  static SaveGame _fromJson(Map<String, dynamic> j) => SaveGame(
        name: j['name'] as String? ?? 'Egg Pilot',
        photo: j['photo'] as String?,
        eggs: j['eggs'] as int? ?? 0,
        unlocked: (j['unlocked'] as List?)?.cast<String>() ?? const ['bird_1'],
        selected: j['selected'] as String? ?? 'bird_1',
        highestLevel: j['highestLevel'] as int? ?? 1,
        stars: (j['stars'] as Map?)?.map((k, v) => MapEntry(int.parse('$k'), v as int)) ?? {},
        best: (j['best'] as Map?)?.map((k, v) => MapEntry(int.parse('$k'), v as int)) ?? {},
        endlessBest: j['endlessBest'] as int? ?? 0,
        dailyBest: (j['dailyBest'] as Map?)?.map((k, v) => MapEntry('$k', v as int)) ?? {},
        kaserBest: (j['kaserBest'] as Map?)?.map((k, v) => MapEntry('$k', v as int)) ?? {},
        kaserDone: j['kaserDone'] as String?,
        lastDaily: j['lastDaily'] as String?,
        sound: j['sound'] as bool? ?? true,
        seenTutorial: j['seenTutorial'] as bool? ?? false,
        totalRuns: j['totalRuns'] as int? ?? 0,
        freeSkips: j['freeSkips'] as int? ?? 1,
        skipAwards: j['skipAwards'] as int? ?? 0,
        gameLevels: (j['gameLevels'] as Map?)?.map((k, v) => MapEntry('$k', v as int)) ??
            const {'racer': 1, 'puzzle': 1, 'sort': 1},
        roundsSpent: j['roundsSpent'] as int? ?? 0,
        bossesBeaten: (j['bossesBeaten'] as List?)?.map((e) => e as int).toList() ?? const [],
        bossesLost: (j['bossesLost'] as List?)?.map((e) => e as int).toList() ?? const [],
        bossesPassed: (j['bossesPassed'] as List?)?.map((e) => e as int).toList() ?? const [],
      );

  Map<String, dynamic> _toJson() => {
        'name': name,
        'photo': photo,
        'eggs': eggs,
        'unlocked': unlocked,
        'selected': selected,
        'highestLevel': highestLevel,
        'stars': stars.map((k, v) => MapEntry('$k', v)),
        'best': best.map((k, v) => MapEntry('$k', v)),
        'endlessBest': endlessBest,
        'dailyBest': dailyBest,
        'kaserBest': kaserBest,
        'kaserDone': kaserDone,
        'lastDaily': lastDaily,
        'sound': sound,
        'seenTutorial': seenTutorial,
        'totalRuns': totalRuns,
        'freeSkips': freeSkips,
        'skipAwards': skipAwards,
        'gameLevels': gameLevels,
        'roundsSpent': roundsSpent,
        'bossesBeaten': bossesBeaten,
        'bossesLost': bossesLost,
        'bossesPassed': bossesPassed,
      };

  /// A bird can leave the roster (Fluffy Bat became a boss). A save written
  /// before that still names it: drop ids the roster no longer knows, and if
  /// the chosen bird is one of them, put him on the best bird he actually owns
  /// rather than a missing tile or an empty selection.
  void sanitiseBirds() {
    final known = {for (final c in kCharacters) c.id};
    final owned = unlocked.where(known.contains).toList();
    if (!owned.contains('bird_1')) owned.insert(0, 'bird_1');
    unlocked = owned;
    if (!unlocked.contains(selected)) {
      var best = unlocked.first;
      for (final id in unlocked) {
        if (characterById(id).price > characterById(best).price) best = id;
      }
      selected = best;
    }
  }

  /// A test build opens the map up to its test level without touching the
  /// stored save, so the same phone can go back to the real build afterwards.
  static void applyTestUnlock(SaveGame save) {
    if (kTestUnlockLevel > 0 && save.highestLevel < kTestUnlockLevel) {
      save.highestLevel = kTestUnlockLevel;
    }
  }

  static Future<SaveGame> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return SaveGame();
    try {
      return _fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return SaveGame();
    }
  }

  /// Writes the save where the player is: always on this device, and to their
  /// account too when they are signed in.
  Future<void> save() async {
    if (kTestNoSave) return; // a test build reads the save, never writes it
    await saveLocal();
    Cloud.instance.pushQuietly(_toJson());
  }

  /// Local only. Used when adopting a cloud save, so it is not pushed back up
  /// unchanged the moment it lands.
  Future<void> saveLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_toJson()));
  }

  /// Take the account's copy as the truth (cloud wins on sign-in).
  Future<void> adopt(Map<String, dynamic> json) async {
    final other = _fromJson(json);
    name = other.name;
    photo = other.photo;
    eggs = other.eggs;
    unlocked = other.unlocked;
    selected = other.selected;
    highestLevel = other.highestLevel;
    stars = other.stars;
    best = other.best;
    endlessBest = other.endlessBest;
    dailyBest = other.dailyBest;
    kaserBest = other.kaserBest;
    kaserDone = other.kaserDone;
    lastDaily = other.lastDaily;
    sound = other.sound;
    seenTutorial = other.seenTutorial;
    totalRuns = other.totalRuns;
    bossesPassed = [...other.bossesPassed];
    freeSkips = other.freeSkips;
    skipAwards = other.skipAwards;
    gameLevels = other.gameLevels;
    roundsSpent = other.roundsSpent;
    bossesBeaten = List<int>.from(other.bossesBeaten);
    bossesLost = List<int>.from(other.bossesLost);
    await saveLocal();
    sanitiseBirds();
  }

  /// The whole save as the JSON that goes over the wire.
  Map<String, dynamic> toJson() => _toJson();

  int get totalStars => stars.values.fold(0, (a, b) => a + b);

  /// Local date, used for the daily challenge.
  static String todayKey() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
