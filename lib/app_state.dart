import 'package:flutter/material.dart';
import 'models.dart';
import 'save_game.dart';

/// Holds the save file and the few rules that change it.
class AppState extends ChangeNotifier {
  AppState(this.save);

  final SaveGame save;

  /// The save was replaced from outside the app's own edits (a sign-in pulled a
  /// cloud row down), so screens should redraw from it.
  void refresh() => notifyListeners();

  bool owns(String id) => save.unlocked.contains(id);

  bool canBuy(CharacterData c) => save.eggs >= c.price;

  Future<void> buy(CharacterData c) async {
    if (owns(c.id) || !canBuy(c)) return;
    save.eggs -= c.price;
    save.unlocked = [...save.unlocked, c.id];
    save.selected = c.id;
    await save.save();
    notifyListeners();
  }

  Future<void> select(CharacterData c) async {
    if (!owns(c.id)) return;
    save.selected = c.id;
    await save.save();
    notifyListeners();
  }

  Future<void> toggleSound() async {
    save.sound = !save.sound;
    await save.save();
    notifyListeners();
  }

  /// Called when the bird crashes: eggs are kept, best scores are updated.
  Future<void> recordDeath({required int eggs, required int passed, int? levelId, bool endless = false, bool daily = false}) async {
    save.eggs += eggs;
    save.totalRuns++;
    if (endless) {
      save.endlessBest = passed > save.endlessBest ? passed : save.endlessBest;
    } else if (daily) {
      final key = SaveGame.todayKey();
      final prev = save.dailyBest[key] ?? 0;
      save.dailyBest = {...save.dailyBest, key: passed > prev ? passed : prev};
    } else if (levelId != null) {
      final prev = save.best[levelId] ?? 0;
      save.best = {...save.best, levelId: passed > prev ? passed : prev};
    }
    await save.save();
    notifyListeners();
  }

  /// Called when a level is cleared: stars, eggs and the next level.
  Future<int> recordClear({required int levelId, required int eggs, required int totalEggs}) async {
    final stars = starsFor(eggs: eggs, totalEggs: totalEggs);
    final bonus = 5 + stars * 3;
    save.eggs += eggs + bonus;
    final prevStars = save.stars[levelId] ?? 0;
    save.stars = {...save.stars, levelId: stars > prevStars ? stars : prevStars};
    // Every kLevelsPerFreeSkip levels cleared hands him another free skip.
    final earned = save.stars.length ~/ kLevelsPerFreeSkip;
    if (earned > save.skipAwards) {
      save.freeSkips += earned - save.skipAwards;
      save.skipAwards = earned;
    }
    if (levelId + 1 > save.highestLevel && levelId < LevelConfig.totalLevels) {
      save.highestLevel = levelId + 1;
    }
    save.totalRuns++;
    await save.save();
    notifyListeners();
    return stars;
  }

  /// Spends one of the free pipe skips he is holding.
  Future<void> useFreeSkip() async {
    if (save.freeSkips <= 0) return;
    save.freeSkips--;
    await save.save();
    notifyListeners();
  }

  /// Pays the egg price of a pipe skip.
  Future<void> spendEggs(int amount) async {
    save.eggs = save.eggs - amount < 0 ? 0 : save.eggs - amount;
    await save.save();
    notifyListeners();
  }

  /// Daily challenge reward, once per day.
  Future<int> recordDailyClear({required int eggs, required int passed}) async {
    final key = SaveGame.todayKey();
    final firstToday = save.lastDaily != key;
    final reward = firstToday ? 25 : 0;
    save.eggs += eggs + reward;
    save.dailyBest = {...save.dailyBest, key: passed};
    save.lastDaily = key;
    save.totalRuns++;
    await save.save();
    notifyListeners();
    return reward;
  }
}
