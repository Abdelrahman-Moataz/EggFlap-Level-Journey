import 'package:flutter/material.dart';
import 'app_state.dart';
import 'audio.dart';
import 'brand.dart';
import 'cloud.dart';
import 'save_game.dart';
import 'screens/home_screen.dart';
import 'game/sprites.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Cloud.init();
  final save = await SaveGame.load();
  if (Cloud.instance.signedIn) {
    try {
      final cloud = await Cloud.instance.pull();
      if (cloud != null) await save.adopt(cloud);
    } catch (_) {
      // Offline start: the local save is already loaded and play carries on.
    }
  }
  await BirdSprites.loadAll();
  Sfx.instance.enabled = save.sound;
  Sfx.instance.init();
  runApp(EggQuestApp(state: AppState(save)));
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
      home: HomeScreen(state: state),
    );
  }
}
