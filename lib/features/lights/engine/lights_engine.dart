import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Une grille de Lumières : cases allumées, et nombre minimal de touches.
class LightsPuzzle {
  const LightsPuzzle({
    required this.size,
    required this.lit,
    required this.minMoves,
  });

  final int size;

  /// Cases allumées au départ.
  final List<bool> lit;

  /// Plus petit nombre de touches qui éteint tout.
  final int minMoves;

  /// Étoiles selon le nombre de coups joués (3 : parfait).
  int stars(int moves) => LightsEngine.starsFor(moves, minMoves);
}

abstract final class LightsEngine {
  static LightsPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 4,
    Difficulty.medium => 5,
    Difficulty.hard => 6,
    Difficulty.expert => 7,
  };

  /// Nombre de touches mélangées au départ.
  static int pressesFor(Difficulty d) => switch (d) {
    Difficulty.easy => 5,
    Difficulty.medium => 8,
    Difficulty.hard => 11,
    Difficulty.expert => 15,
  };

  static LightsPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final n = sizeFor(difficulty);
    final count = pressesFor(difficulty);
    final minWanted = count ~/ 2 + 1;
    LightsPuzzle? best;
    for (var attempt = 0; attempt < 200; attempt++) {
      final cells = rng.shuffled(List.generate(n * n, (i) => i));
      var lit = List<bool>.filled(n * n, false);
      for (final c in cells.take(count)) {
        lit = press(lit, n, c);
      }
      final solution = solve(lit, n)!;
      final puzzle = LightsPuzzle(size: n, lit: lit, minMoves: solution.length);
      if (best == null || puzzle.minMoves > best.minMoves) best = puzzle;
      if (puzzle.minMoves >= minWanted) return puzzle;
    }
    return best!;
  }

  /// Étoiles : 3 si on atteint le minimum, 2 de près, 1 sinon.
  static int starsFor(int moves, int minMoves) {
    if (moves <= minMoves) return 3;
    if (moves <= minMoves + (minMoves ~/ 2) + 2) return 2;
    return 1;
  }

  /// Cases basculées par une touche en [cell] : elle-même et ses 4 voisines.
  static List<int> affected(int n, int cell) {
    final r = cell ~/ n, c = cell % n;
    return [
      cell,
      if (r > 0) cell - n,
      if (r < n - 1) cell + n,
      if (c > 0) cell - 1,
      if (c < n - 1) cell + 1,
    ];
  }

  /// Nouvel état après une touche en [cell].
  static List<bool> press(List<bool> lit, int n, int cell) {
    final next = List<bool>.of(lit);
    for (final i in affected(n, cell)) {
      next[i] = !next[i];
    }
    return next;
  }

  /// Un minimum de touches (indices triés) qui éteint tout, ou `null` si la
  /// grille est insoluble.
  ///
  /// Les touches de la première ligne imposent toutes les autres : une case
  /// encore allumée ne peut plus être éteinte que par celle du dessous. On
  /// essaie donc chaque première ligne (128 au plus) et on garde la solution
  /// la plus courte. Chaque ligne tient sur [n] bits, sans grand entier, que
  /// la version web ne saurait pas calculer.
  static List<int>? solve(List<bool> lit, int n) {
    final full = (1 << n) - 1;
    final rows = [
      for (var r = 0; r < n; r++)
        [
          for (var c = 0; c < n; c++)
            if (lit[r * n + c]) 1 << c,
        ].fold(0, (row, bit) => row | bit),
    ];
    List<int>? best;
    for (var first = 0; first <= full; first++) {
      final presses = <int>[];
      var above = 0, current = first;
      for (var r = 0; r < n; r++) {
        presses.add(current);
        final left =
            (rows[r] ^ above ^ current ^ (current << 1) ^ (current >> 1)) &
            full;
        above = current;
        current = left;
      }
      // Il resterait des cases allumées sur la dernière ligne.
      if (current != 0) continue;
      final touches = [
        for (var i = 0; i < n * n; i++)
          if ((presses[i ~/ n] >> (i % n)) & 1 == 1) i,
      ];
      if (best == null || touches.length < best.length) best = touches;
    }
    return best;
  }
}
