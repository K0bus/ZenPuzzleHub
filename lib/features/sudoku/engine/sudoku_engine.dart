import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';
import 'sudoku_rules.dart';
import 'sudoku_solver.dart';

class SudokuPuzzle {
  const SudokuPuzzle({
    required this.spec,
    required this.givens,
    required this.solution,
  });

  final SudokuSpec spec;

  /// Chiffres de départ (0 = case vide).
  final List<int> givens;
  final List<int> solution;
}

abstract final class SudokuEngine {
  static SudokuPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.variant, session.difficulty);

  static SudokuPuzzle generateWith(
    Prng rng,
    String variant,
    Difficulty difficulty,
  ) {
    for (var attempt = 0; attempt < 60; attempt++) {
      final spec = specFor(variant, rng);
      final solver = SudokuSolver(spec);
      final solution = List<int>.filled(spec.cellCount, 0);
      final found = solver.countSolutions(
        List<int>.filled(spec.cellCount, 0),
        limit: 1,
        maxNodes: 30000,
        rng: rng,
        out: solution,
      );
      if (found != 1) continue;
      final givens = _dig(solver, solution, targetClues(spec, difficulty), rng);
      return SudokuPuzzle(spec: spec, givens: givens, solution: solution);
    }
    throw StateError('Aucune grille valide pour $variant');
  }

  static SudokuSpec specFor(String variant, Prng rng) => switch (variant) {
    'mini6' => SudokuSpec.boxes(6, 2, 3),
    'jigsaw6' => SudokuSpec(
      size: 6,
      regions: irregularRegions(6, 2, 3, rng),
      irregular: true,
    ),
    'jigsaw9' => SudokuSpec(
      size: 9,
      regions: irregularRegions(9, 3, 3, rng),
      irregular: true,
    ),
    'x9' => SudokuSpec.boxes(9, 3, 3, diagonals: true),
    'knight9' => SudokuSpec.boxes(9, 3, 3, antiKnight: true),
    _ => SudokuSpec.boxes(9, 3, 3),
  };

  /// Nombre d'indices visés selon la difficulté.
  static int targetClues(SudokuSpec spec, Difficulty d) {
    if (spec.size == 6) {
      return switch (d) {
        Difficulty.easy => 20,
        Difficulty.medium => 16,
        Difficulty.hard => 13,
        Difficulty.expert => 11,
      };
    }
    return switch (d) {
      Difficulty.easy => 40,
      Difficulty.medium => 33,
      Difficulty.hard => 28,
      Difficulty.expert => 24,
    };
  }

  /// Retire des chiffres tant que la solution reste unique.
  static List<int> _dig(
    SudokuSolver solver,
    List<int> solution,
    int target,
    Prng rng,
  ) {
    final givens = List<int>.of(solution);
    var clues = givens.length;
    for (final cell in rng.shuffled(List.generate(givens.length, (i) => i))) {
      if (clues <= target) break;
      final keep = givens[cell];
      givens[cell] = 0;
      if (solver.countSolutions(givens, maxNodes: 20000) == 1) {
        clues--;
      } else {
        givens[cell] = keep;
      }
    }
    return givens;
  }

  /// Zones irrégulières : on part des blocs classiques et on échange des
  /// cases voisines entre zones, en gardant chaque zone d'un seul tenant.
  static List<int> irregularRegions(int n, int boxRows, int boxCols, Prng rng) {
    final regions = boxRegions(n, boxRows, boxCols);
    final wanted = n * n;
    var done = 0;
    for (var tries = 0; tries < wanted * 60 && done < wanted; tries++) {
      final a = rng.nextInt(n * n);
      final (ar, ac) = (a ~/ n, a % n);
      final (dr, dc) = rng.pick(const [(0, 1), (1, 0), (0, -1), (-1, 0)]);
      final br = ar + dr, bc = ac + dc;
      if (br < 0 || br >= n || bc < 0 || bc >= n) continue;
      final b = br * n + bc;
      final ra = regions[a], rb = regions[b];
      if (ra == rb) continue;
      regions[a] = rb;
      regions[b] = ra;
      if (_connected(regions, n, ra) && _connected(regions, n, rb)) {
        done++;
      } else {
        regions[a] = ra;
        regions[b] = rb;
      }
    }
    return regions;
  }

  static bool _connected(List<int> regions, int n, int region) {
    final cells = [
      for (var i = 0; i < regions.length; i++)
        if (regions[i] == region) i,
    ];
    final seen = {cells.first};
    final stack = [cells.first];
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      final r = i ~/ n, c = i % n;
      for (final j in [
        if (r > 0) i - n,
        if (r < n - 1) i + n,
        if (c > 0) i - 1,
        if (c < n - 1) i + 1,
      ]) {
        if (regions[j] == region && seen.add(j)) stack.add(j);
      }
    }
    return seen.length == cells.length;
  }
}
