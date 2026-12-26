// Harnais : victoire et défaite, quittées en pleine animation ou menées à
// terme (carte de fin, galets qui s'envolent, nouvelle grille).
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';

import 'harness/game_harness.dart';

void main() {
  setUpAll(loadRoboto);
  for (final kind in harnessKinds) {
    group(kind.title, () {
      for (final ending in Ending.values.where((e) => e != Ending.none)) {
        for (final (name, size, scale) in const [
          ('320x568', Size(320, 568), 1.5),
          ('411x891', Size(411, 891), 1.0),
        ]) {
          testWidgets('${ending.name} $name ×$scale', (tester) async {
            await exerciseGame(
              tester,
              kind: kind,
              difficulty: Difficulty.medium,
              variant: kind.variants.first.id,
              size: size,
              textScale: scale,
              ending: ending,
            );
          });
        }
      }
    });
  }
}
