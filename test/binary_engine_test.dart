import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/binary/engine/binary_engine.dart';

BinaryRules rulesOf(BinaryPuzzle p) => BinaryRules(p.size, p.hSigns, p.vSigns);

void main() {
  for (final signs in [false, true]) {
    group(signs ? 'Binaire avec signes' : 'Binaire classique', () {
      for (final d in Difficulty.values) {
        test('${d.name} : solution valide et unique', () {
          for (var seed = 1; seed <= 3; seed++) {
            final p = BinaryEngine.generateWith(Prng(seed), d, signs: signs);
            final rules = rulesOf(p);
            expect(p.size, BinaryEngine.sizeFor(d));
            expect(p.solution.every((v) => v == sun || v == moon), isTrue);
            expect(rules.conflicts(p.solution), isEmpty);
            for (var k = 0; k < p.size; k++) {
              for (var axis = 0; axis < 2; axis++) {
                final suns = rules
                    .line(axis, k)
                    .where((i) => p.solution[i] == sun)
                    .length;
                expect(suns, p.size ~/ 2);
              }
            }
            for (var i = 0; i < p.givens.length; i++) {
              if (p.givens[i] != 0) expect(p.givens[i], p.solution[i]);
            }
            expect(rules.countSolutions(p.givens), 1);
            expect(p.hasSigns, signs);
          }
        });
      }
    });
  }

  test('même graine, même grille', () {
    final a = BinaryEngine.generateWith(Prng(42), Difficulty.medium);
    final b = BinaryEngine.generateWith(Prng(42), Difficulty.medium);
    final c = BinaryEngine.generateWith(Prng(43), Difficulty.medium);
    expect(a.solution, b.solution);
    expect(a.givens, b.givens);
    expect(a.solution, isNot(c.solution));
  });

  test('les règles détectent trois identiques, surcharge et doublons', () {
    final rules = BinaryRules(4, List.filled(12, 0), List.filled(16, 0));
    final triple = [1, 1, 1, 0, ...List.filled(12, 0)];
    expect(rules.conflicts(triple), {0, 1, 2});
    final over = [2, 2, 0, 2, ...List.filled(12, 0)];
    expect(rules.conflicts(over), {0, 1, 3});
    final dup = [1, 2, 1, 2, 1, 2, 1, 2, 0, 0, 0, 0, 0, 0, 0, 0];
    expect(rules.conflicts(dup), containsAll([0, 1, 2, 3, 4, 5, 6, 7]));
    expect(
      rules.canPlace(
        List.filled(16, 0)
          ..[0] = 1
          ..[1] = 1,
        2,
        1,
      ),
      isFalse,
    );
  });

  test('les signes = et × sont respectés', () {
    final h = List.filled(12, 0)..[0] = signSame;
    final rules = BinaryRules(4, h, List.filled(16, 0));
    final g = List.filled(16, 0)..[0] = sun;
    expect(rules.canPlace(g, 1, moon), isFalse);
    expect(rules.canPlace(g, 1, sun), isTrue);
  });
}
