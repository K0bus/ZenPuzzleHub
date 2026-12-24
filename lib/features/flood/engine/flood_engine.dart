import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Une grille d'inondation : cases colorées, budget de coups atteignable.
class FloodPuzzle {
  const FloodPuzzle({
    required this.size,
    required this.colors,
    required this.cells,
    required this.budget,
    required this.solution,
  });

  final int size;

  /// Nombre de couleurs de la palette.
  final int colors;

  /// Couleur (0..colors-1) de chaque case, ligne par ligne.
  final List<int> cells;

  /// Coups autorisés (solution approchante + marge).
  final int budget;

  /// Une suite de couleurs qui unifie la grille en moins de [budget] coups.
  final List<int> solution;
}

abstract final class FloodEngine {
  static FloodPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 8,
    Difficulty.medium => 10,
    Difficulty.hard => 12,
    Difficulty.expert => 14,
  };

  static int colorsFor(Difficulty d) => switch (d) {
    Difficulty.easy => 4,
    Difficulty.medium => 5,
    Difficulty.hard => 6,
    Difficulty.expert => 6,
  };

  /// Part de marge laissée au joueur par rapport à la solution approchante.
  static double slackFor(Difficulty d) => switch (d) {
    Difficulty.easy => 0.30,
    Difficulty.medium => 0.18,
    Difficulty.hard => 0.10,
    Difficulty.expert => 0.04,
  };

  static FloodPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final n = sizeFor(difficulty);
    final k = colorsFor(difficulty);
    List<int> cells;
    do {
      cells = List.generate(n * n, (_) => rng.nextInt(k));
    } while (isUniform(cells));
    final solution = solve(cells, n, k);
    final budget =
        solution.length + (solution.length * slackFor(difficulty)).ceil();
    return FloodPuzzle(
      size: n,
      colors: k,
      cells: cells,
      budget: budget,
      solution: solution,
    );
  }

  static bool isUniform(List<int> cells) => cells.every((c) => c == cells[0]);

  static const _dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)];

  /// Cases de la zone connectée au coin (case 0), de même couleur.
  static List<int> region(List<int> cells, int size) {
    final color = cells[0];
    final seen = List.filled(cells.length, false)..[0] = true;
    final out = <int>[0];
    for (var h = 0; h < out.length; h++) {
      final i = out[h];
      final r = i ~/ size, c = i % size;
      for (final (dr, dc) in _dirs) {
        final nr = r + dr, nc = c + dc;
        if (nr < 0 || nc < 0 || nr >= size || nc >= size) continue;
        final j = nr * size + nc;
        if (!seen[j] && cells[j] == color) {
          seen[j] = true;
          out.add(j);
        }
      }
    }
    return out;
  }

  /// Distance (en cases, dans la zone) depuis le coin ; -1 hors de la zone.
  /// Sert à l'onde de remplissage : l'ordre de [region] est déjà un parcours
  /// en largeur, on le réutilise.
  static List<int> regionDistances(List<int> cells, int size) {
    final dist = List.filled(cells.length, -1)..[0] = 0;
    final color = cells[0];
    final queue = <int>[0];
    for (var h = 0; h < queue.length; h++) {
      final i = queue[h];
      final r = i ~/ size, c = i % size;
      for (final (dr, dc) in _dirs) {
        final nr = r + dr, nc = c + dc;
        if (nr < 0 || nc < 0 || nr >= size || nc >= size) continue;
        final j = nr * size + nc;
        if (dist[j] < 0 && cells[j] == color) {
          dist[j] = dist[i] + 1;
          queue.add(j);
        }
      }
    }
    return dist;
  }

  /// Joue [color] : la zone du coin prend cette couleur. Renvoie vrai si la
  /// grille a changé (couleur différente de celle de la zone).
  static bool flood(List<int> cells, int size, int color) {
    if (cells[0] == color) return false;
    for (final i in region(cells, size)) {
      cells[i] = color;
    }
    return true;
  }

  /// Solution approchante : à chaque coup, la couleur qui agrandit le plus la
  /// zone, en regardant deux coups à l'avance. Déterministe (égalités :
  /// couleur la plus petite). Une solution valide, pas forcément optimale.
  static List<int> solve(List<int> start, int size, int colors) {
    final cells = List<int>.of(start);
    final moves = <int>[];
    while (!isUniform(cells)) {
      var best = -1;
      var bestScore = -1;
      for (var c = 0; c < colors; c++) {
        if (c == cells[0]) continue;
        final a = List<int>.of(cells);
        flood(a, size, c);
        final gain = region(a, size).length;
        if (gain == region(cells, size).length) continue; // aucune voisine
        var score = gain * 1000;
        if (isUniform(a)) {
          score = 1 << 30;
        } else {
          var second = 0;
          for (var d = 0; d < colors; d++) {
            if (d == a[0]) continue;
            final b = List<int>.of(a);
            flood(b, size, d);
            final g = region(b, size).length;
            if (g > second) second = g;
          }
          score += second;
        }
        if (score > bestScore) {
          bestScore = score;
          best = c;
        }
      }
      flood(cells, size, best);
      moves.add(best);
    }
    return moves;
  }
}
