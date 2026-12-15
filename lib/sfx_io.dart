import 'audio.dart';
import 'package:audioplayers/audioplayers.dart';

/// Sound on Android and the desktop builds, where the platform player is the
/// right tool and there is no per-event pipeline restart to pay for.
const _names = ['flap', 'point', 'egg', 'hit', 'win', 'lose', 'click', 'clear1', 'clear2', 'clear3', 'shield_break', 'kaser_01_start', 'kaser_02_first_pipe', 'kaser_03_ten', 'kaser_04_twenty', 'kaser_05_burst', 'kaser_06_egg', 'kaser_07_shield', 'kaser_08_saved', 'kaser_09_near', 'kaser_10_fast', 'kaser_11_crash', 'kaser_12_record', 'kaser_13_daily_start', 'kaser_14_daily_done'];

String _file(String name) =>
    name.startsWith('kaser_') ? 'sounds/$name.mp3' : 'sounds/$name.wav';

/// The app build is Android and desktop, where sound plays normally.
bool sfxPlatformMuted() => false;

String sfxBuildId() => '';

Future<void> sfxLoadBuildId() async {}

String sfxDebug() =>
    'audio app build\nplayers=${_players.length} enabled=${Sfx.instance.enabled}';

final Map<String, AudioPlayer> _players = {};
bool _started = false;

Future<void> sfxInit() async {
  if (_started) return;
  _started = true;
  for (final name in _names) {
    final p = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    await p.setSource(AssetSource(_file(name)));
    _players[name] = p;
  }
}

void sfxPlay(String name) {
  final p = _players[name];
  if (p == null) return;
  p.stop().then((_) => p.resume()).catchError((_) {});
}
