import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

class KingsPuzzle {
  const KingsPuzzle({
    required this.size,
    required this.regions,
    required this.solution,
  });

  final int size;

  /// Couleur (zone) de chaque case.
  final List<int> regions;

  /// Colonne du roi pour chaque ligne.
  final List<int> solution;

  bool isKing(int cell) => solution[cell ~/ size] == cell % size;
}

abstract final class KingsEngine {
  static KingsPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 5,
    Difficulty.medium => 6,
    Difficulty.hard => 7,
    Difficulty.expert => 8,
  };

  static KingsPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final n = sizeFor(difficulty);
    for (var attempt = 0; attempt < 3000; attempt++) {
      final kings = _placeKings(n, rng);
      if (kings == null) continue;
      final regions = _growRegions(n, kings, rng);
      if (_repair(n, regions, kings, rng)) {
        return KingsPuzzle(size: n, regions: regions, solution: kings);
      }
    }
    throw StateError('Aucune grille de rois unique trouvée');
  }

  /// Un roi par ligne et par colonne, jamais au contact d'un autre.
  static List<int>? _placeKings(int n, Prng rng) {
    final cols = List<int>.filled(n, -1);
    final used = List<bool>.filled(n, false);
    bool rec(int r) {
      if (r == n) return true;
      for (final c in rng.shuffled(List.generate(n, (i) => i))) {
        if (used[c]) continue;
        if (r > 0 && (cols[r - 1] - c).abs() <= 1) continue;
        cols[r] = c;
        used[c] = true;
        if (rec(r + 1)) return true;
        used[c] = false;
      }
      return false;
    }

    return rec(0) ? cols : null;
  }

  /// Fait pousser une zone autour de chaque roi, au hasard.
  static List<int> _growRegions(int n, List<int> kings, Prng rng) {
    final regions = List<int>.filled(n * n, -1);
    for (var r = 0; r < n; r++) {
      regions[r * n + kings[r]] = r;
    }
    var left = n * n - n;
    while (left > 0) {
      final i = rng.nextInt(n * n);
      if (regions[i] != -1) continue;
      final around = [
        for (final j in neighbors(n, i))
          if (regions[j] != -1) regions[j],
      ];
      if (around.isEmpty) continue;
      regions[i] = rng.pick(around);
      left--;
    }
    return regions;
  }

  static List<int> neighbors(int n, int i) {
    final r = i ~/ n, c = i % n;
    return [
      if (r > 0) i - n,
      if (r < n - 1) i + n,
      if (c > 0) i - 1,
      if (c < n - 1) i + 1,
    ];
  }

  /// Retouche les zones jusqu'à ce que la solution soit unique.
  static bool _repair(int n, List<int> regions, List<int> kings, Prng rng) {
    for (var step = 0; step < 40; step++) {
      final other = <int>[];
      final count = countSolutions(
        n,
        regions,
        limit: 2,
        other: other,
        avoid: kings,
      );
      if (count == 1) return true;
      // Une autre solution existe : on déplace une de ses cases vers une zone
      // voisine pour la casser.
      final candidates = [
        for (var r = 0; r < n; r++)
          if (other[r] != kings[r]) r * n + other[r],
      ];
      var moved = false;
      for (final cell in rng.shuffled(candidates)) {
        final from = regions[cell];
        final targets = {
          for (final j in neighbors(n, cell))
            if (regions[j] != from) regions[j],
        }.toList();
        if (targets.isEmpty) continue;
        regions[cell] = rng.pick(targets);
        if (_connected(n, regions, from)) {
          moved = true;
          break;
        }
        regions[cell] = from;
      }
      if (!moved) return false;
    }
    return false;
  }

  static bool _connected(int n, List<int> regions, int region) {
    final cells = [
      for (var i = 0; i < regions.length; i++)
        if (regions[i] == region) i,
    ];
    if (cells.isEmpty) return false;
    final seen = {cells.first};
    final stack = [cells.first];
    while (stack.isNotEmpty) {
      for (final j in neighbors(n, stack.removeLast())) {
        if (regions[j] == region && seen.add(j)) stack.add(j);
      }
    }
    return seen.length == cells.length;
  }

  /// Compte les placements valides (jusqu'à [limit]). Si [avoid] est donné,
  /// la première solution différente de [avoid] est copiée dans [other].
  static int countSolutions(
    int n,
    List<int> regions, {
    int limit = 2,
    List<int>? other,
    List<int>? avoid,
  }) {
    final cols = List<int>.filled(n, -1);
    var usedCols = 0, usedRegions = 0, count = 0;
    var captured = false;
    void rec(int r) {
      if (count >= limit) return;
      if (r == n) {
        count++;
        if (other != null && !captured) {
          final differs =
              avoid == null ||
              List.generate(n, (i) => cols[i] != avoid[i]).any((d) => d);
          if (differs) {
            other
              ..clear()
              ..addAll(cols);
            captured = true;
          }
        }
        return;
      }
      for (var c = 0; c < n; c++) {
        if (usedCols & (1 << c) != 0) continue;
        if (r > 0 && (cols[r - 1] - c).abs() <= 1) continue;
        final reg = regions[r * n + c];
        if (usedRegions & (1 << reg) != 0) continue;
        cols[r] = c;
        usedCols |= 1 << c;
        usedRegions |= 1 << reg;
        rec(r + 1);
        usedCols &= ~(1 << c);
        usedRegions &= ~(1 << reg);
      }
    }

    rec(0);
    return count;
  }
}
