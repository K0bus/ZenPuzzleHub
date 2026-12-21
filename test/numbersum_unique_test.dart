import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/numbersum/engine/numbersum_engine.dart';

void main() {
  for (final d in Difficulty.values) {
    test('Sommes ${d.name} : solution unique', () {
      var unique = 0;
      for (var seed = 0; seed < 30; seed++) {
        final p = NumberSumEngine.generateWith(Prng(seed), d);
        if (NumberSumEngine.countSolutions(p) == 1) unique++;
      }
      expect(unique, 30);
    });
  }
}
