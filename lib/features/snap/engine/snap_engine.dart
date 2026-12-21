import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

class SnapPuzzle {
  const SnapPuzzle({
    required this.size,
    required this.path,
    required this.numbers,
  });

  final int size;

  /// Tracé prévu : toutes les cases, dans l'ordre.
  final List<int> path;

  /// Numéros affichés : case → numéro (1 au départ, le plus grand à la fin).
  final Map<int, int> numbers;

  int get lastNumber => numbers.length;
}

abstract final class SnapEngine {
  static SnapPuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 5,
    Difficulty.medium => 6,
    Difficulty.hard => 7,
    Difficulty.expert => 8,
  };

  static SnapPuzzle generateWith(Prng rng, Difficulty difficulty) {
    final n = sizeFor(difficulty);
    final path = hamiltonianPath(n, rng);
    final count = switch (difficulty) {
      Difficulty.easy => n * n ~/ 3,
      Difficulty.medium => n * n ~/ 4,
      Difficulty.hard => n * n ~/ 6,
      Difficulty.expert => n * n ~/ 8,
    }.clamp(3, n * n);
    // Le départ et l'arrivée, plus des étapes réparties au hasard.
    final inner =
        rng
            .shuffled(List.generate(path.length - 2, (i) => i + 1))
            .take(count - 2)
            .toList()
          ..sort();
    final stops = [0, ...inner, path.length - 1];
    return SnapPuzzle(
      size: n,
      path: path,
      numbers: {for (var k = 0; k < stops.length; k++) path[stops[k]]: k + 1},
    );
  }

  /// Chemin passant une fois par chaque case, obtenu en partant d'un serpentin
  /// et en appliquant de nombreux « backbites » aléatoires.
  static List<int> hamiltonianPath(int n, Prng rng) {
    var path = <int>[
      for (var r = 0; r < n; r++)
        for (var c = 0; c < n; c++) r * n + (r.isEven ? c : n - 1 - c),
    ];
    final steps = n * n * 40;
    for (var s = 0; s < steps; s++) {
      if (rng.nextBool()) path = path.reversed.toList();
      final tail = path.last;
      final options = neighbors(
        n,
        tail,
      ).where((x) => x != path[path.length - 2]).toList();
      final target = rng.pick(options);
      final i = path.indexOf(target);
      // Relie la queue à `target`, puis renverse le segment qui suivait.
      path = [...path.sublist(0, i + 1), ...path.sublist(i + 1).reversed];
    }
    return path;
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

  static bool adjacent(int n, int a, int b) => neighbors(n, a).contains(b);
}
