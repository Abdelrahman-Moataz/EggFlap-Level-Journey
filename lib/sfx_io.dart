import 'audio.dart';
import 'sound_names.dart';
import 'package:audioplayers/audioplayers.dart';

/// Sound on Android and the desktop builds, where the platform player is the
/// right tool and there is no per-event pipeline restart to pay for.
const _names = kSoundNames;

String _file(String name) => soundFile(name);

/// The app build is Android and desktop, where sound plays normally.
bool sfxPlatformMuted() => false;

String sfxBuildId() => '';

Future<void> sfxLoadBuildId() async {}

String sfxDebug() =>
    'audio app build\nplayers=${_players.length} enabled=${Sfx.instance.enabled}';

final Map<String, AudioPlayer> _players = {};

/// Every player used to ask Android for audio focus, which means each sound
/// that started took focus from the one before it. A voice line began, a flap
/// or a coin played over it, and the voice stopped: in a run he heard the one
/// line that plays on its own, on the mode's opening screen, and nothing else.
/// A game mixes its own sounds, so no player asks for focus now.
AudioContext _mixContext() => AudioContext(
      android: const AudioContextAndroid(
        contentType: AndroidContentType.sonification,
        usageType: AndroidUsageType.game,
        audioFocus: AndroidAudioFocus.none,
      ),
      iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient, options: const {}),
    );
bool _started = false;

Future<void> sfxInit() async {
  if (_started) return;
  _started = true;
  for (final name in _names) {
    // One missing or unreadable file costs that cue, never the whole set: the
    // first failure used to break the loop and silence everything after it.
    try {
      final p = AudioPlayer();
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setAudioContext(_mixContext());
      await p.setSource(AssetSource(_file(name)));
      _players[name] = p;
    } catch (_) {}
  }
}

void sfxPlay(String name) {
  final p = _players[name];
  if (p == null) return;
  p.stop().then((_) => p.resume()).catchError((_) {});
}
