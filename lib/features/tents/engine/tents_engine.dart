import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Une grille de Tentes : des arbres, et pour chaque ligne / colonne le
/// nombre de tentes attendu. [tents] est l'unique solution.
class TentsPuzzle {
  const TentsPuzzle({
    required this.size,
    required this.trees,
    required this.tents,
    required this.rowCounts,
    required this.colCounts,
  });

  final int size;

  /// Vrai pour les cases qui portent un arbre.
  final List<bool> trees;

  /// Solution : vrai pour les cases qui portent une tente.
  final List<bool> tents;
  final List<int> rowCounts;
  final List<int> colCounts;

  int get treeCount => trees.where((t) => t).length;
}

abstract final class TentsEngine {
  static TentsPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 6,
    Difficulty.medium => 8,
    Difficulty.hard => 10,
    Difficulty.expert => 12,
  };

  /// Cases orthogonalement voisines de [i].
  static List<int> orthogonal(int i, int n) {
    final r = i ~/ n, c = i % n;
    return [
      if (r > 0) i - n,
      if (c > 0) i - 1,
      if (c < n - 1) i + 1,
      if (r < n - 1) i + n,
    ];
  }

  /// Deux cases distinctes se touchent-elles (même en diagonale) ?
  static bool touching(int a, int b, int n) =>
      a != b && (a ~/ n - b ~/ n).abs() <= 1 && (a % n - b % n).abs() <= 1;

  static TentsPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final n = sizeFor(difficulty);
    TentsPuzzle? last;
    for (var attempt = 0; attempt < 4000; attempt++) {
      final puzzle = candidate(rng, n);
      if (puzzle == null) continue;
      last = puzzle;
      if (countSolutions(puzzle) == 1) return puzzle;
    }
    return last!;
  }

  /// Tire une grille au hasard (solution pas forcément unique) : des tentes sans contact puis un arbre voisin pour chacune.
  static TentsPuzzle? candidate(Prng rng, int n) {
    final target = (n * n * 0.24).round();
    final tents = List.filled(n * n, false);
    final trees = List.filled(n * n, false);
    final order = rng.shuffled(List.generate(n * n, (i) => i));
    final placed = <int>[];
    for (final cell in order) {
      if (placed.length >= target) break;
      if (placed.any((p) => touching(p, cell, n))) continue;
      tents[cell] = true;
      placed.add(cell);
    }
    // Chaque tente reçoit un arbre voisin, libre de tente et d'arbre.
    for (final t in rng.shuffled(placed)) {
      final free = [
        for (final o in orthogonal(t, n))
          if (!tents[o] && !trees[o]) o,
      ];
      if (free.isEmpty) return null;
      trees[rng.pick(free)] = true;
    }
    return TentsPuzzle(
      size: n,
      trees: trees,
      tents: tents,
      rowCounts: [
        for (var r = 0; r < n; r++)
          [for (var c = 0; c < n; c++) tents[r * n + c]].where((v) => v).length,
      ],
      colCounts: [
        for (var c = 0; c < n; c++)
          [for (var r = 0; r < n; r++) tents[r * n + c]].where((v) => v).length,
      ],
    );
  }

  /// Une disposition de tentes respecte-t-elle toutes les règles ?
  static bool isValid(TentsPuzzle p, List<bool> tents) {
    final n = p.size;
    final list = [
      for (var i = 0; i < n * n; i++)
        if (tents[i]) i,
    ];
    if (list.length != p.treeCount) return false;
    for (var r = 0; r < n; r++) {
      if (list.where((t) => t ~/ n == r).length != p.rowCounts[r]) return false;
    }
    for (var c = 0; c < n; c++) {
      if (list.where((t) => t % n == c).length != p.colCounts[c]) return false;
    }
    for (var a = 0; a < list.length; a++) {
      for (var b = a + 1; b < list.length; b++) {
        if (touching(list[a], list[b], n)) return false;
      }
    }
    return _perfectMatching(p.trees, list, n);
  }

  /// Chaque tente peut-elle être appariée à un arbre voisin, 1 pour 1 ?
  static bool _perfectMatching(List<bool> trees, List<int> tents, int n) {
    final owner = <int, int>{}; // arbre -> indice de tente
    bool augment(int t, Set<int> seen) {
      for (final o in orthogonal(tents[t], n)) {
        if (!trees[o] || !seen.add(o)) continue;
        final cur = owner[o];
        if (cur == null || augment(cur, seen)) {
          owner[o] = t;
          return true;
        }
      }
      return false;
    }

    for (var t = 0; t < tents.length; t++) {
      if (!augment(t, {})) return false;
    }
    return true;
  }

  /// Compte les solutions (jusqu'à [limit]).
  static int countSolutions(TentsPuzzle p, {int limit = 2}) {
    final n = p.size;
    final total = n * n;
    final cand = List.generate(
      total,
      (i) => !p.trees[i] && orthogonal(i, n).any((o) => p.trees[o]),
    );
    // Candidates restantes (cases à décider, y compris la courante).
    final rowLeft = List<int>.filled(n, 0);
    final colLeft = List<int>.filled(n, 0);
    for (var i = 0; i < total; i++) {
      if (cand[i]) {
        rowLeft[i ~/ n]++;
        colLeft[i % n]++;
      }
    }
    final rowNeed = List<int>.of(p.rowCounts);
    final colNeed = List<int>.of(p.colCounts);
    final tent = List.filled(total, false);
    var count = 0;

    // Un arbre est « clos » une fois sa case du dessous décidée : il lui faut
    // alors une tente voisine.
    bool treeServed(int tree) => orthogonal(tree, n).any((o) => tent[o]);

    void rec(int i) {
      if (count >= limit) return;
      if (i == total) {
        if (rowNeed.every((v) => v == 0) && colNeed.every((v) => v == 0)) {
          final list = [
            for (var k = 0; k < total; k++)
              if (tent[k]) k,
          ];
          if (_perfectMatching(p.trees, list, n)) count++;
        }
        return;
      }
      final r = i ~/ n, c = i % n;
      // Fin de ligne : la ligne doit être complète.
      void next() {
        // L'arbre juste au-dessus de (r, c) a désormais tous ses voisins décidés.
        if (r > 0 && p.trees[i - n] && !treeServed(i - n)) return;
        // Dernière ligne : un arbre est clos une fois sa voisine de droite
        // décidée (ou lui-même, au bord).
        if (r == n - 1) {
          if (c > 0 && p.trees[i - 1] && !treeServed(i - 1)) return;
          if (c == n - 1 && p.trees[i] && !treeServed(i)) return;
        }
        rec(i + 1);
      }

      final isCand = cand[i];
      if (isCand) {
        rowLeft[r]--;
        colLeft[c]--;
      }
      final okRowEnd = c != n - 1; // contrôle appliqué après la décision
      bool prune() {
        if (rowNeed[r] > rowLeft[r]) return false;
        if (colNeed[c] > colLeft[c]) return false;
        if (!okRowEnd && rowNeed[r] != 0) return false;
        if (r == n - 1 && colNeed[c] != 0) return false;
        return true;
      }

      // Cas « pas de tente ».
      if (prune()) next();
      // Cas « tente ».
      if (isCand && rowNeed[r] > 0 && colNeed[c] > 0) {
        final clash =
            (c > 0 && tent[i - 1]) ||
            (r > 0 &&
                (tent[i - n] ||
                    (c > 0 && tent[i - n - 1]) ||
                    (c < n - 1 && tent[i - n + 1])));
        if (!clash) {
          tent[i] = true;
          rowNeed[r]--;
          colNeed[c]--;
          if (prune()) next();
          rowNeed[r]++;
          colNeed[c]++;
          tent[i] = false;
        }
      }
      if (isCand) {
        rowLeft[r]++;
        colLeft[c]++;
      }
    }

    rec(0);
    return count;
  }
}
