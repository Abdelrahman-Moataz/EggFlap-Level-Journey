import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/app_state.dart';
import 'package:eggquest/game/engine.dart';
import 'package:eggquest/game/environments.dart';
import 'package:eggquest/game/painter.dart';
import 'package:eggquest/game/sprites.dart';
import 'package:eggquest/models.dart';
import 'package:eggquest/save_game.dart';
import 'package:eggquest/screens/game_screen.dart';

void main() {
  test('clearing the last level starts the finale, and other levels do not', () {
    EggGame make(int level) {
      final c = characterById('bird_1');
      final g = EggGame(level: LevelConfig.forLevel(level), character: c, perk: Perk.forKey(c.perkKey));
      g.width = 390;
      g.height = 844;
      g.phase = GamePhase.playing;
      g.passed = g.level.pipes;
      g.finishing = true;
      g.finishX = g.birdX + 2;
      return g;
    }

    final last = make(kTotalLevels);
    for (var i = 0; i < 12; i++) {
      last.birdY = 400;
      last.update(1 / 60);
    }
    expect(last.phase, GamePhase.cleared);
    expect(last.finale, isTrue);

    final other = make(kTotalLevels - 1);
    for (var i = 0; i < 12; i++) {
      other.birdY = 400;
      other.update(1 / 60);
    }
    expect(other.phase, GamePhase.cleared);
    expect(other.finale, isFalse);
  });
}
