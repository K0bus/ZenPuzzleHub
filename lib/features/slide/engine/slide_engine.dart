import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Un taquin : `tiles[i]` est le numéro de la tuile en case `i` (0 = vide).
class SlidePuzzle {
  const SlidePuzzle({required this.size, required this.tiles});

  final int size;
  final List<int> tiles;
}

abstract final class SlideEngine {
  static SlidePuzzle generate(GameSession session) =>
      generateWith(Prng(session.seed), session.difficulty);

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 3,
    Difficulty.medium => 4,
    Difficulty.hard => 4,
    Difficulty.expert => 5,
  };

  /// Nombre de coups de mélange depuis l'état résolu.
  static int depthFor(Difficulty d) => switch (d) {
    Difficulty.easy => 40,
    Difficulty.medium => 90,
    Difficulty.hard => 220,
    Difficulty.expert => 260,
  };

  /// État résolu : 1, 2, … puis la case vide en bas à droite.
  static List<int> solved(int n) => [for (var i = 1; i < n * n; i++) i, 0];

  static bool isSolved(List<int> tiles) {
    for (var i = 0; i < tiles.length - 1; i++) {
      if (tiles[i] != i + 1) return false;
    }
    return tiles.last == 0;
  }

  /// Mélange par coups légaux depuis l'état résolu : toujours soluble.
  static SlidePuzzle generateWith(Prng rng, Difficulty difficulty) {
    final n = sizeFor(difficulty);
    final tiles = solved(n);
    var blank = tiles.length - 1;
    var previous = -1;
    var steps = depthFor(difficulty);
    while (steps > 0 || isSolved(tiles)) {
      final options = [
        for (final j in neighbors(blank, n))
          if (j != previous) j,
      ];
      final next = rng.pick(options);
      tiles[blank] = tiles[next];
      tiles[next] = 0;
      previous = blank;
      blank = next;
      steps--;
    }
    return SlidePuzzle(size: n, tiles: tiles);
  }

  /// Cases voisines (haut, bas, gauche, droite) de [index].
  static List<int> neighbors(int index, int n) {
    final r = index ~/ n, c = index % n;
    return [
      if (r > 0) index - n,
      if (r < n - 1) index + n,
      if (c > 0) index - 1,
      if (c < n - 1) index + 1,
    ];
  }

  /// Faire glisser la rangée qui part de la tuile [index] vers la case vide :
  /// renvoie l'ancienne place de la case vide, ou `null` si le coup est
  /// illégal (tuile hors de la ligne ou colonne du vide, ou case vide).
  static int? slide(List<int> tiles, int n, int index) {
    final blank = tiles.indexOf(0);
    if (index == blank) return null;
    final sameRow = index ~/ n == blank ~/ n;
    final sameCol = index % n == blank % n;
    if (!sameRow && !sameCol) return null;
    final step = sameRow ? (index > blank ? 1 : -1) : (index > blank ? n : -n);
    var at = blank;
    while (at != index) {
      tiles[at] = tiles[at + step];
      at += step;
    }
    tiles[index] = 0;
    return blank;
  }

  /// Condition classique de parité : la position est atteignable depuis
  /// l'état résolu.
  static bool isSolvable(List<int> tiles, int n) {
    var inversions = 0;
    final seq = tiles.where((t) => t != 0).toList();
    for (var i = 0; i < seq.length; i++) {
      for (var j = i + 1; j < seq.length; j++) {
        if (seq[i] > seq[j]) inversions++;
      }
    }
    if (n.isOdd) return inversions.isEven;
    final blankFromBottom = n - tiles.indexOf(0) ~/ n;
    return (inversions + blankFromBottom).isOdd;
  }
}
