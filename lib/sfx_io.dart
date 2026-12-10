import 'package:audioplayers/audioplayers.dart';

/// Sound on Android and the desktop builds, where the platform player is the
/// right tool and there is no per-event pipeline restart to pay for.
const _names = ['flap', 'point', 'egg', 'hit', 'win', 'lose', 'click'];

final Map<String, AudioPlayer> _players = {};
bool _started = false;

Future<void> sfxInit() async {
  if (_started) return;
  _started = true;
  for (final name in _names) {
    final p = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    await p.setSource(AssetSource('sounds/$name.wav'));
    _players[name] = p;
  }
}

void sfxPlay(String name) {
  final p = _players[name];
  if (p == null) return;
  p.stop().then((_) => p.resume()).catchError((_) {});
}
