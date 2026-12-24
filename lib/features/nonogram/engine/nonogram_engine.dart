import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Une grille de Nonogram : motif caché et indices de lignes/colonnes.
class NonogramPuzzle {
  const NonogramPuzzle({
    required this.size,
    required this.solution,
    required this.rowClues,
    required this.colClues,
  });

  final int size;

  /// Motif à retrouver : vrai pour une case pleine (ligne par ligne).
  final List<bool> solution;

  /// Longueurs des blocs pleins de chaque ligne ; `[0]` pour une ligne vide.
  final List<List<int>> rowClues;
  final List<List<int>> colClues;
}

/// État connu d'une case pendant la résolution.
enum Known { unknown, filled, empty }

abstract final class NonogramEngine {
  static NonogramPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 5,
    Difficulty.medium => 8,
    Difficulty.hard => 10,
    Difficulty.expert => 12,
  };

  /// Indices d'une ligne de cases (`[0]` si elle est vide).
  static List<int> cluesOf(List<bool> line) {
    final out = <int>[];
    var run = 0;
    for (final v in line) {
      if (v) {
        run++;
      } else if (run > 0) {
        out.add(run);
        run = 0;
      }
    }
    if (run > 0) out.add(run);
    return out.isEmpty ? const [0] : out;
  }

  static NonogramPuzzle fromSolution(int n, List<bool> solution) =>
      NonogramPuzzle(
        size: n,
        solution: solution,
        rowClues: [
          for (var r = 0; r < n; r++)
            cluesOf([for (var c = 0; c < n; c++) solution[r * n + c]]),
        ],
        colClues: [
          for (var c = 0; c < n; c++)
            cluesOf([for (var r = 0; r < n; r++) solution[r * n + c]]),
        ],
      );

  /// Génère un motif dont la solution est unique, et même résoluble par
  /// simple déduction ligne par ligne (jamais besoin de deviner).
  static NonogramPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final n = sizeFor(difficulty);
    for (var attempt = 0; attempt < 60; attempt++) {
      final density = 0.5 + rng.nextDouble() * 0.12;
      final sol = List.generate(n * n, (_) => rng.nextBool(density));
      if (_hasEmptyLine(sol, n)) continue;
      final puzzle = fromSolution(n, sol);
      if (solveByLines(puzzle).solved) return puzzle;
    }
    // Réparation : on remplit une case indéterminée à la fois, ce qui
    // modifie les indices, jusqu'à ce que la déduction suffise.
    final sol = List.generate(n * n, (_) => rng.nextBool(0.58));
    for (var i = 0; i < n * n * 2; i++) {
      final puzzle = fromSolution(n, sol);
      final res = solveByLines(puzzle);
      if (res.solved && !_hasEmptyLine(sol, n)) return puzzle;
      final open = [
        for (var k = 0; k < n * n; k++)
          if (res.cells[k] == Known.unknown) k,
      ];
      if (open.isEmpty) {
        // Contradiction impossible ici : on force une case vide.
        sol[rng.nextInt(n * n)] = true;
      } else {
        sol[rng.pick(open)] = true;
      }
    }
    return fromSolution(n, List.filled(n * n, true));
  }

  static bool _hasEmptyLine(List<bool> sol, int n) {
    for (var k = 0; k < n; k++) {
      var row = false, col = false;
      for (var j = 0; j < n; j++) {
        row |= sol[k * n + j];
        col |= sol[j * n + k];
      }
      if (!row || !col) return true;
    }
    return false;
  }

  /// Résout par déductions ligne par ligne, jusqu'à stabilité.
  static LineSolve solveByLines(NonogramPuzzle p) {
    final n = p.size;
    final cells = List.filled(n * n, Known.unknown);
    var changed = true;
    var contradiction = false;
    while (changed && !contradiction) {
      changed = false;
      for (var line = 0; line < 2 * n && !contradiction; line++) {
        final isRow = line < n;
        final k = isRow ? line : line - n;
        final idx = [for (var j = 0; j < n; j++) isRow ? k * n + j : j * n + k];
        final res = solveLine(isRow ? p.rowClues[k] : p.colClues[k], [
          for (final i in idx) cells[i],
        ]);
        if (res == null) {
          contradiction = true;
          break;
        }
        for (var j = 0; j < n; j++) {
          if (cells[idx[j]] == Known.unknown && res[j] != Known.unknown) {
            cells[idx[j]] = res[j];
            changed = true;
          }
        }
      }
    }
    return LineSolve(
      cells,
      solved: !contradiction && !cells.contains(Known.unknown),
    );
  }

  /// Déduit ce qui est forcé dans une ligne, d'après ses indices et ce qu'on
  /// en sait déjà ; `null` si ces données sont contradictoires.
  static List<Known>? solveLine(List<int> clues, List<Known> known) {
    final n = known.length;
    final blocks = clues.length == 1 && clues[0] == 0 ? const <int>[] : clues;
    // Pour chaque position et bloc, les cases possiblement pleines / vides
    // sur l'ensemble des placements valides du reste de la ligne.
    final memo = <int, (int, int)?>{};
    final seen = <int>{};
    (int, int)? rec(int i, int j) {
      final key = i * (blocks.length + 1) + j;
      if (seen.contains(key)) return memo[key];
      seen.add(key);
      (int, int)? result;
      void merge((int, int)? r, int addFill, int addEmpty) {
        if (r == null) return;
        result = result == null
            ? (r.$1 | addFill, r.$2 | addEmpty)
            : (result!.$1 | r.$1 | addFill, result!.$2 | r.$2 | addEmpty);
      }

      if (j == blocks.length) {
        // Plus de bloc : le reste doit être vide.
        var ok = true;
        var empties = 0;
        for (var k = i; k < n; k++) {
          if (known[k] == Known.filled) {
            ok = false;
            break;
          }
          empties |= 1 << k;
        }
        if (ok) result = (0, empties);
      } else if (i < n) {
        // Cette case reste vide.
        if (known[i] != Known.filled) merge(rec(i + 1, j), 0, 1 << i);
        // Ou le bloc j commence ici.
        final len = blocks[j];
        if (i + len <= n) {
          var ok = true;
          var mask = 0;
          for (var k = i; k < i + len; k++) {
            if (known[k] == Known.empty) {
              ok = false;
              break;
            }
            mask |= 1 << k;
          }
          if (ok && i + len < n && known[i + len] == Known.filled) ok = false;
          if (ok) {
            final end = i + len;
            final sep = end < n ? 1 << end : 0;
            merge(rec(end < n ? end + 1 : n, j + 1), mask, sep);
          }
        }
      }
      return memo[key] = result;
    }

    final all = rec(0, 0);
    if (all == null) return null;
    return [
      for (var i = 0; i < n; i++)
        switch (((all.$1 >> i) & 1, (all.$2 >> i) & 1)) {
          (1, 0) => Known.filled,
          (0, 1) => Known.empty,
          _ => Known.unknown,
        },
    ];
  }

  /// Compte les solutions (jusqu'à [limit]) par recherche exhaustive guidée
  /// par la déduction : sert à vérifier l'unicité de façon indépendante.
  static int countSolutions(NonogramPuzzle p, {int limit = 2}) {
    final n = p.size;
    var count = 0;
    void search(List<Known> cells) {
      if (count >= limit) return;
      final state = List<Known>.of(cells);
      // Propage jusqu'à stabilité.
      var changed = true;
      while (changed) {
        changed = false;
        for (var line = 0; line < 2 * n; line++) {
          final isRow = line < n;
          final k = isRow ? line : line - n;
          final idx = [
            for (var j = 0; j < n; j++) isRow ? k * n + j : j * n + k,
          ];
          final res = solveLine(isRow ? p.rowClues[k] : p.colClues[k], [
            for (final i in idx) state[i],
          ]);
          if (res == null) return;
          for (var j = 0; j < n; j++) {
            if (state[idx[j]] == Known.unknown && res[j] != Known.unknown) {
              state[idx[j]] = res[j];
              changed = true;
            }
          }
        }
      }
      final open = state.indexOf(Known.unknown);
      if (open < 0) {
        count++;
        return;
      }
      search([...state]..[open] = Known.filled);
      search([...state]..[open] = Known.empty);
    }

    search(List.filled(n * n, Known.unknown));
    return count;
  }
}

class LineSolve {
  const LineSolve(this.cells, {required this.solved});

  final List<Known> cells;
  final bool solved;
}
