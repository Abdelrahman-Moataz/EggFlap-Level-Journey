import 'dart:async';

import 'package:flutter/material.dart';
import 'app_state.dart';
import 'audio.dart';
import 'brand.dart';
import 'cloud.dart';
import 'models.dart';
import 'save_game.dart';
import 'screens/home_screen.dart';
import 'screens/game_screen.dart';
import 'game/sprites.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final save = await SaveGame.load();
  await BirdSprites.loadAll();
  Sfx.instance.enabled = save.sound;
  Sfx.instance.init();
  const autoLevel = int.fromEnvironment('EGG_AUTO_LEVEL');
  if (autoLevel > 0) save.highestLevel = LevelConfig.totalLevels;
  final state = AppState(save);
  runApp(EggQuestApp(state: state));
  // The account path connects after the game is on screen. Waiting for it
  // before the first frame meant a slow or blocked connection to the cloud
  // host left the player staring at a blank page instead of playing.
  unawaited(_connectCloud(save, state));
}

Future<void> _connectCloud(SaveGame save, AppState state) async {
  try {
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
        fontFamily: 'Quicksand',
        scaffoldBackgroundColor: kSkyBottom,
        colorScheme: ColorScheme.fromSeed(seedColor: kSkyBottom),
      ),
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
