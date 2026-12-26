// Harnais : toutes les variantes × règles spéciales × difficultés, sur le plus
// petit écran avec un texte agrandi (le pire cas pour la mise en page).
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';

import 'harness/game_harness.dart';

void main() {
  setUpAll(loadRoboto);
  for (final kind in harnessKinds) {
    group(kind.title, () {
      final twists = kind.twists.isEmpty
          ? const ['none']
          : kind.twists.map((t) => t.id).toList();
      for (final variant in kind.variants.map((v) => v.id)) {
        for (final twist in twists) {
          for (final d in Difficulty.values) {
            testWidgets('$variant/$twist ${d.name}', (tester) async {
              await exerciseGame(
                tester,
                kind: kind,
                difficulty: d,
                variant: variant,
                twist: twist,
                size: const Size(320, 568),
                textScale: 1.5,
                seed: 31 * d.index + variant.length,
              );
            });
          }
        }
      }
    });
  }
}
