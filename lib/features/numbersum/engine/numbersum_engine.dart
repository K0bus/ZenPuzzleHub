import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

class NumberSumPuzzle {
  const NumberSumPuzzle({
    required this.size,
    required this.values,
    required this.keep,
    required this.rowTargets,
    required this.colTargets,
  });

  final int size;
  final List<int> values;

  /// Solution : vrai pour les cases à garder.
  final List<bool> keep;
  final List<int> rowTargets;
  final List<int> colTargets;
}

abstract final class NumberSumEngine {
  static NumberSumPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 4,
    Difficulty.medium => 5,
    Difficulty.hard => 6,
    Difficulty.expert => 7,
  };

  static NumberSumPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final n = sizeFor(difficulty);
    NumberSumPuzzle? last;
    for (var attempt = 0; attempt < 400; attempt++) {
      final values = List.generate(n * n, (_) => rng.range(1, 9));
      final keep = List.generate(n * n, (_) => rng.nextBool(0.55));
      // Au moins une case gardée et une retirée par ligne et par colonne.
      for (var k = 0; k < n; k++) {
        _ensureMix(keep, [for (var c = 0; c < n; c++) k * n + c], rng);
        _ensureMix(keep, [for (var r = 0; r < n; r++) r * n + k], rng);
      }
      final puzzle = NumberSumPuzzle(
        size: n,
        values: values,
        keep: keep,
        rowTargets: [
          for (var r = 0; r < n; r++)
            [
              for (var c = 0; c < n; c++)
                if (keep[r * n + c]) values[r * n + c],
            ].fold(0, (a, b) => a + b),
        ],
        colTargets: [
          for (var c = 0; c < n; c++)
            [
              for (var r = 0; r < n; r++)
                if (keep[r * n + c]) values[r * n + c],
            ].fold(0, (a, b) => a + b),
        ],
      );
      last = puzzle;
      if (countSolutions(puzzle) == 1) return puzzle;
    }
    return last!;
  }

  static void _ensureMix(List<bool> keep, List<int> cells, Prng rng) {
    if (cells.every((c) => keep[c])) keep[rng.pick(cells)] = false;
    if (cells.every((c) => !keep[c])) keep[rng.pick(cells)] = true;
  }

  /// Compte les façons de choisir les cases (jusqu'à [limit]).
  static int countSolutions(NumberSumPuzzle p, {int limit = 2}) {
    final n = p.size;
    final rowRem = List<int>.of(p.rowTargets);
    final colRem = List<int>.of(p.colTargets);
    final rowAvail = List<int>.filled(n, 0);
    final colAvail = List<int>.filled(n, 0);
    for (var i = 0; i < n * n; i++) {
      rowAvail[i ~/ n] += p.values[i];
      colAvail[i % n] += p.values[i];
    }
    var count = 0;
    void rec(int i) {
      if (count >= limit) return;
      if (i == n * n) {
        count++;
        return;
      }
      final r = i ~/ n, c = i % n, v = p.values[i];
      rowAvail[r] -= v;
      colAvail[c] -= v;
      if (rowRem[r] >= v && colRem[c] >= v) {
        rowRem[r] -= v;
        colRem[c] -= v;
        if (rowRem[r] <= rowAvail[r] && colRem[c] <= colAvail[c]) rec(i + 1);
        rowRem[r] += v;
        colRem[c] += v;
      }
      if (rowRem[r] <= rowAvail[r] && colRem[c] <= colAvail[c]) rec(i + 1);
      rowAvail[r] += v;
      colAvail[c] += v;
    }

    rec(0);
    return count;
  }
}
