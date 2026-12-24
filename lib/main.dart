import 'dart:async';

import 'package:flutter/material.dart';
import 'app_state.dart';
import 'audio.dart';
import 'boot_signal.dart';
import 'brand.dart';
import 'cloud.dart';
import 'notifications.dart';
import 'dev_flags.dart';
import 'models.dart';
import 'perf.dart';
import 'save_game.dart';
import 'screens/home_screen.dart';
import 'screens/game_screen.dart';
import 'widgets/audio_debug.dart';
import 'game/sprites.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Perf.read();
  DevFlags.read();
  final save = await SaveGame.load();
  SaveGame.applyTestUnlock(save);
  save.sanitiseBirds();
  // Only the bird the player is flying has to be on screen at the start. The
  // rest of the set is about a megabyte of PNGs; loading all of it here held
  // the first frame back for seconds on a phone, which is what made the
  // loading screen sit there and then drop onto a black canvas.
  if (DevFlags.openBird.isNotEmpty && kCharacters.any((c) => c.id == DevFlags.openBird)) {
    save.selected = DevFlags.openBird;
  }
  await BirdSprites.loadCharacter(save.selected);
  Sfx.instance.enabled = save.sound;
  Sfx.instance.init();
  // Read notification settings before the first frame, so home knows whether
  // the one-time reminder explanation is still due.
  await Notify.instance.load();
  const autoLevel = int.fromEnvironment('EGG_AUTO_LEVEL');
  if (autoLevel > 0) save.highestLevel = LevelConfig.totalLevels;
  if (DevFlags.openEggs > 0) save.eggs = DevFlags.openEggs;
  if (DevFlags.openLevel > 0) {
    save.highestLevel = DevFlags.openLevel.clamp(1, LevelConfig.totalLevels);
  }
  final state = AppState(save);
  runApp(EggQuestApp(state: state));
  // Every launch pushes the come-back reminder out from now.
  unawaited(Notify.instance.refresh(playedToday: save.lastDaily == SaveGame.todayKey()));
  // Two frames in: the first one has been built and painted, so the page can
  // take its loading screen down without showing an empty canvas.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    WidgetsBinding.instance.addPostFrameCallback((_) => signalBootReady());
  });
  // Everything else the game needs, behind the running app: the rest of the
  // birds, then the account pull. Neither can hold the first frame back.
  unawaited(_loadRest(save, state));
}

Future<void> _loadRest(SaveGame save, AppState state) async {
  try {
    await BirdSprites.loadAll();
    state.refresh();
  } catch (_) {
    // A bird that will not decode costs the shop its preview, not the game.
  }
  await _connectCloud(save, state);
}

Future<void> _connectCloud(SaveGame save, AppState state) async {
  try {
    // A test build never touches the account: no pull that could replace the
    // open board with the real save, and nothing pushed back up.
    if (kTestNoSave) return;
    if (!await Cloud.ensureReady()) return;
    if (!Cloud.instance.signedIn) return;
    final cloud = await Cloud.instance.pull();
    if (cloud == null) return;
    await save.adopt(cloud);
    state.refresh();
  } catch (_) {
    // Offline start: the local save is already loaded and play carries on.
  }
}

class EggQuestApp extends StatelessWidget {
  const EggQuestApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kGameName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Fredoka',
        scaffoldBackgroundColor: kSkyBottom,
        colorScheme: ColorScheme.fromSeed(seedColor: kSkyBottom),
      ),
      // ?audio=1 prints the audio state on the screen; a phone has no console.
      builder: (context, child) {
        final show = Uri.base.queryParameters['audio'] == '1';
        if (!show || child == null) return child ?? const SizedBox.shrink();
        return AudioDebugOverlay(child: child);
      },
      home: const int.fromEnvironment('EGG_AUTO_LEVEL') > 0
          ? GameScreen(
              state: state,
              level: LevelConfig.forLevel(const int.fromEnvironment('EGG_AUTO_LEVEL')),
              levelId: const int.fromEnvironment('EGG_AUTO_LEVEL'),
            )
          : HomeScreen(state: state),
    );
  }
}
