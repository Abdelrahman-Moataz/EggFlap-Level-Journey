import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/sound_names.dart';

/// The bug this guards against: the Android audio code kept its own list of
/// sound names after the files were replaced, asked for files that no longer
/// existed, and its preload stopped at the first miss, so only the flap played.
/// A name with no file behind it is now a test failure, not a silent phone.
void main() {
  test('every sound name has a file in assets/sounds', () {
    final dir = Directory('assets/sounds');
    expect(dir.existsSync(), isTrue, reason: 'assets/sounds is missing');
    final onDisk = dir
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toSet();

    final missing = <String>[];
    for (final name in kSoundNames) {
      final file = soundFile(name).split('/').last;
      if (!onDisk.contains(file)) missing.add('$name -> $file');
    }
    expect(missing, isEmpty, reason: 'names with no file: $missing');
  });

  test('no two names point at the same file', () {
    final files = kSoundNames.map(soundFile).toList();
    expect(files.toSet().length, files.length);
  });
}
