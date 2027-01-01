import 'dart:typed_data';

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
  ///
  /// On ne repeint rien : la zone ne fait que grandir, il suffit de suivre ses
  /// cases et de compter celles que chaque couleur lui ajouterait.
  static List<int> solve(List<int> start, int size, int colors) {
    final total = start.length;
    final cells = Uint8List.fromList(start);
    final near = _neighbors(size);
    // Zone courante, zone essayée, et copie jetable pour le second coup.
    var zone = _Zone(total)..add(0);
    var tried = _Zone(total);
    final beyond = _Zone(total);
    final gains = Int32List(colors);
    zone.spread(cells, near, cells[0]);
    var color = cells[0];
    final moves = <int>[];
    while (zone.length < total) {
      var best = -1;
      var bestScore = -1;
      for (var c = 0; c < colors; c++) {
        if (c == color) continue;
        tried
          ..copy(zone)
          ..spread(cells, near, c);
        final gain = tried.length;
        if (gain == zone.length) continue; // aucune voisine
        var score = gain * 1000;
        if (gain == total) {
          score = 1 << 30;
        } else {
          // Second coup : chaque groupe voisin compte pour sa couleur.
          gains.fillRange(0, colors, 0);
          beyond.copy(tried);
          var second = 0;
          for (var h = 0; h < gain; h++) {
            final i = tried.cells[h];
            for (var k = 4 * i; k < 4 * i + 4; k++) {
              final j = near[k];
              if (j < 0 || beyond.has[j] != 0) continue;
              final d = cells[j];
              final before = beyond.length;
              beyond
                ..add(j)
                ..spread(cells, near, d, from: before);
              final g = gains[d] += beyond.length - before;
              if (g > second) second = g;
            }
          }
          score += gain + second;
        }
        if (score > bestScore) {
          bestScore = score;
          best = c;
        }
      }
      tried
        ..copy(zone)
        ..spread(cells, near, best);
      (zone, tried) = (tried, zone);
      color = best;
      moves.add(best);
    }
    return moves;
  }

  /// Quatre voisines par case (-1 : hors de la grille).
  static Int16List _neighbors(int size) {
    final out = Int16List(4 * size * size)..fillRange(0, 4 * size * size, -1);
    for (var i = 0; i < size * size; i++) {
      final c = i % size;
      if (i >= size) out[4 * i] = i - size;
      if (i < size * (size - 1)) out[4 * i + 1] = i + size;
      if (c > 0) out[4 * i + 2] = i - 1;
      if (c < size - 1) out[4 * i + 3] = i + 1;
    }
    return out;
  }
}

/// Un ensemble de cases qui ne fait que grandir.
class _Zone {
  _Zone(int total) : cells = Int16List(total), has = Uint8List(total);

  final Int16List cells;
  final Uint8List has;
  int length = 0;

  void add(int i) {
    has[i] = 1;
    cells[length++] = i;
  }

  void copy(_Zone o) {
    cells.setRange(0, o.length, o.cells);
    has.setAll(0, o.has);
    length = o.length;
  }

  /// Ajoute les cases de [color] reliées à celles rangées depuis [from].
  void spread(Uint8List grid, Int16List near, int color, {int from = 0}) {
    for (var h = from; h < length; h++) {
      final i = cells[h];
      for (var k = 4 * i; k < 4 * i + 4; k++) {
        final j = near[k];
        if (j >= 0 && has[j] == 0 && grid[j] == color) add(j);
      }
    }
  }
}
