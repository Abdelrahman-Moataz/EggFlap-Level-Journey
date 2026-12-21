import 'dart:async';

import 'package:flutter/material.dart';
import '../brand.dart';
import 'dev_flags.dart';
import 'models.dart';
import 'notifications.dart';
import 'save_game.dart';

/// Holds the save file and the few rules that change it.
class AppState extends ChangeNotifier {
  AppState(this.save);

  final SaveGame save;

  /// The save was replaced from outside the app's own edits (a sign-in pulled a
  /// cloud row down), so screens should redraw from it.
  void refresh() => notifyListeners();

  /// A run was finished. The come-back reminder moves three days out again, so
  /// it only ever fires after a real absence, and the one-time "want a nudge?"
  /// sheet becomes allowed to appear.
  void _noteRun() {
    unawaited(Notify.instance.markPlayed());
    unawaited(Notify.instance.refresh(playedToday: save.lastDaily == SaveGame.todayKey()));
  }

  /// The bird this visit is flying. A `?birds=all` visit can pick any bird
  /// without that pick reaching the save file, so the bird really chosen is
  /// still the bird the next ordinary visit opens on.
  String? _visitBird;

  String get flyingBird => _visitBird ?? save.selected;

  /// Whether the bird can be flown. A `?birds=all` visit owns every bird for
  /// as long as the page is open (see [DevFlags]); nothing is written.
  bool owns(String id) => save.unlocked.contains(id) || DevFlags.allBirds;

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
    if (DevFlags.allBirds) {
      // A look-around visit: the pick lasts as long as the page is open.
      _visitBird = c.id;
      notifyListeners();
      return;
    }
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
  Future<void> recordDeath({required int eggs, required int passed, int? levelId, bool endless = false, bool daily = false, bool kaser = false}) async {
    save.eggs += eggs;
    save.totalRuns++;
    if (kaser) {
      final key = SaveGame.todayKey();
      final prev = save.kaserBest[key] ?? 0;
      save.kaserBest = {...save.kaserBest, key: passed > prev ? passed : prev};
    } else if (endless) {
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
    _noteRun();
  }

  /// The day's Daily Kaser Hwa target was met. Recorded once per day.
  Future<void> markKaserDone() async {
    final key = SaveGame.todayKey();
    if (save.kaserDone == key) return;
    save.kaserDone = key;
    await save.save();
    notifyListeners();
    _noteRun();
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
    _noteRun();
    return stars;
  }

  bool bossBeaten(int levelId) => save.bossesBeaten.contains(levelId);

  bool bossLost(int levelId) => save.bossesLost.contains(levelId);

  /// He ran out of shots. Remembered so the skip is offered next time, and
  /// only then.
  Future<void> recordBossLoss(int levelId) async {
    if (save.bossesLost.contains(levelId)) return;
    save.bossesLost = [...save.bossesLost, levelId];
    await save.save();
    notifyListeners();
  }

  /// He paid the flat pass price to get past a boss. The eggs leave the same
  /// balance everything else uses, the next level opens, and the boss is *not*
  /// marked beaten: its row in the Monsters tab stays locked until he beats it
  /// for real. One pass per level, charged once.
  Future<bool> passBoss({required int levelId}) async {
    if (save.eggs < kBossPassCost) return false;
    if (save.bossesPassed.contains(levelId)) return false;
    save.eggs -= kBossPassCost;
    save.bossesPassed = [...save.bossesPassed, levelId];
    if (levelId + 1 > save.highestLevel && levelId < LevelConfig.totalLevels) {
      save.highestLevel = levelId + 1;
    }
    await save.save();
    notifyListeners();
    return true;
  }

  /// Whether this boss level can be passed right now, and why not when it
  /// cannot. The button reads this so it is never a dead tap.
  bool get hasPassedBosses => save.bossesPassed.isNotEmpty;

  /// A boss went down. The reward is eggs, the level counts as cleared, and
  /// the boss is remembered so it does not have to be fought again.
  Future<void> recordBossWin({required int levelId, required int eggs}) async {
    save.eggs += eggs;
    if (!save.bossesBeaten.contains(levelId)) {
      save.bossesBeaten = [...save.bossesBeaten, levelId];
    }
    final prevStars = save.stars[levelId] ?? 0;
    if (prevStars < 3) save.stars = {...save.stars, levelId: 3};
    if (levelId + 1 > save.highestLevel && levelId < LevelConfig.totalLevels) {
      save.highestLevel = levelId + 1;
    }
    save.totalRuns++;
    await save.save();
    notifyListeners();
    _noteRun();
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

  /// One round is earned for every ten levels cleared.
  int get roundsEarned =>
      kFreeRounds > 0 ? kFreeRounds : (save.highestLevel - 1) ~/ 10;
  int get roundsInHand => roundsEarned - save.roundsSpent;
  int get nextRoundLevel => 10 * (roundsEarned + 1);

  int gameLevel(String id) => save.gameLevels[id] ?? 1;

  /// A round was won: spend one and move that game up a level. A loss never
  /// comes through here, so losing costs nothing.
  Future<void> winRound(String id) async {
    save.roundsSpent += 1;
    save.gameLevels = {...save.gameLevels, id: gameLevel(id) + 1};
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
    _noteRun();
    return reward;
  }
}
