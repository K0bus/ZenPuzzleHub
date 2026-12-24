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
  /// grille est insoluble. Algèbre sur GF(2) : élimination de Gauss, puis on
  /// parcourt les combinaisons du noyau pour trouver la plus courte.
  static List<int>? solve(List<bool> lit, int n) {
    final m = n * n;
    // Ligne i : équation de la case i ; bits 0..m-1 = touches, bit m = état.
    final rows = <int>[];
    for (var i = 0; i < m; i++) {
      var row = lit[i] ? (1 << m) : 0;
      for (final j in affected(n, i)) {
        row |= 1 << j;
      }
      rows.add(row);
    }
    final pivotCol = <int>[];
    var rank = 0;
    for (var col = 0; col < m && rank < m; col++) {
      var p = -1;
      for (var r = rank; r < m; r++) {
        if ((rows[r] >> col) & 1 == 1) {
          p = r;
          break;
        }
      }
      if (p < 0) continue;
      final tmp = rows[p];
      rows[p] = rows[rank];
      rows[rank] = tmp;
      for (var r = 0; r < m; r++) {
        if (r != rank && (rows[r] >> col) & 1 == 1) rows[r] ^= rows[rank];
      }
      pivotCol.add(col);
      rank++;
    }
    for (var r = rank; r < m; r++) {
      if ((rows[r] >> m) & 1 == 1) return null;
    }
    final isPivot = List<bool>.filled(m, false);
    for (final c in pivotCol) {
      isPivot[c] = true;
    }
    final free = [
      for (var c = 0; c < m; c++)
        if (!isPivot[c]) c,
    ];
    final mask = (1 << m) - 1;
    List<int>? best;
    for (var combo = 0; combo < (1 << free.length); combo++) {
      var x = 0;
      for (var k = 0; k < free.length; k++) {
        if ((combo >> k) & 1 == 1) x |= 1 << free[k];
      }
      for (var r = 0; r < rank; r++) {
        // Valeur du pivot = état ^ somme des variables libres de la ligne.
        var v = (rows[r] >> m) & 1;
        v ^= _parity(rows[r] & x & mask);
        if (v == 1) x |= 1 << pivotCol[r];
      }
      final touches = [
        for (var c = 0; c < m; c++)
          if ((x >> c) & 1 == 1) c,
      ];
      if (best == null || touches.length < best.length) best = touches;
    }
    return best;
  }

  static int _parity(int v) {
    var x = v, p = 0;
    while (x != 0) {
      p ^= 1;
      x &= x - 1;
    }
    return p;
  }
}
