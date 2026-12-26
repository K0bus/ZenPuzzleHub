// Harnais : chaque jeu × taille d'écran × échelle de texte × difficulté.
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';

import 'harness/game_harness.dart';

void main() {
  setUpAll(loadRoboto);
  for (final kind in harnessKinds) {
    group(kind.title, () {
      var n = 0;
      for (final MapEntry(key: sizeName, value: size) in screenSizes.entries) {
        for (final scale in const [1.0, 1.5]) {
          // On fait tourner difficulté, variante et règle spéciale d'un cas à
          // l'autre pour couvrir toutes les combinaisons sans les multiplier.
          final i = n++;
          final difficulty = Difficulty.values[i % Difficulty.values.length];
          final variant = kind.variants[i % kind.variants.length].id;
          final twist = kind.twists.isEmpty
              ? 'none'
              : kind.twists[i % kind.twists.length].id;
          testWidgets('$sizeName ×$scale ${difficulty.name} $variant/$twist', (
            tester,
          ) async {
            await exerciseGame(
              tester,
              kind: kind,
              difficulty: difficulty,
              variant: variant,
              twist: twist,
              size: size,
              textScale: scale,
              seed: 1000 + i,
            );
          });
        }
      }
    });
  }
}
