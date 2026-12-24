import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/tents/engine/tents_engine.dart';

/// Compte les solutions par force brute (petites grilles).
int brute(TentsPuzzle p) {
  final total = p.size * p.size;
  var count = 0;
  for (var mask = 0; mask < (1 << total); mask++) {
    final tents = [for (var i = 0; i < total; i++) (mask >> i) & 1 == 1];
    if (TentsEngine.isValid(p, tents)) count++;
  }
  return count;
}

void main() {
  test('le solveur concorde avec la force brute', () {
    final rng = Prng(7);
    var checked = 0;
    for (var i = 0; i < 400 && checked < 60; i++) {
      final p = TentsEngine.candidate(rng, 4);
      if (p == null) continue;
      checked++;
      expect(
        TentsEngine.countSolutions(p, limit: 1000),
        brute(p),
        reason: 'grille $i',
      );
    }
    expect(checked, greaterThan(20));
  });

  test('grilles uniques, valides et de la bonne taille', () {
    for (final d in Difficulty.values) {
      for (var seed = 1; seed <= 12; seed++) {
        final p = TentsEngine.generateWith(Prng(seed), d);
        expect(p.size, TentsEngine.sizeFor(d));
        expect(TentsEngine.isValid(p, p.tents), isTrue);
        expect(TentsEngine.countSolutions(p), 1, reason: '$d seed $seed');
        expect(
          p.tents.where((t) => t).length,
          p.treeCount,
          reason: 'autant de tentes que d’arbres',
        );
      }
    }
  });

  test('tailles de 6×6 à 12×12', () {
    expect(
      [for (final d in Difficulty.values) TentsEngine.sizeFor(d)],
      [6, 8, 10, 12],
    );
  });

  test('règles : contact, comptes et appariement', () {
    // Une seule paire arbre/tente dans un coin.
    const n = 3;
    final trees = List.filled(n * n, false)..[0] = true;
    final tents = List.filled(n * n, false)..[1] = true;
    final p = TentsPuzzle(
      size: n,
      trees: trees,
      tents: tents,
      rowCounts: const [1, 0, 0],
      colCounts: const [0, 1, 0],
    );
    expect(TentsEngine.isValid(p, tents), isTrue);
    // Tente en diagonale de l'arbre : non adjacente.
    final diag = List.filled(n * n, false)..[4] = true;
    expect(TentsEngine.isValid(p, diag), isFalse);
    // Deux tentes qui se touchent en diagonale.
    expect(TentsEngine.touching(0, 4, 3), isTrue);
    expect(TentsEngine.touching(0, 2, 3), isFalse);
    expect(TentsEngine.touching(1, 1, 3), isFalse);
  });

  test('même graine, même grille', () {
    GameSession s(int seed) => GameSession(
      kind: GameKind.tents,
      type: SessionType.free,
      difficulty: Difficulty.hard,
      seed: seed,
      variant: 'standard',
    );
    final a = TentsEngine.generate(s(42));
    final b = TentsEngine.generate(s(42));
    expect(a.trees, b.trees);
    expect(a.tents, b.tents);
    expect(TentsEngine.generate(s(43)).trees, isNot(a.trees));
  });
}
