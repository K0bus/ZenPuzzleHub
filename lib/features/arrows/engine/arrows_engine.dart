import 'dart:math' as math;

import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Directions : 0 nord, 1 est, 2 sud, 3 ouest.
const arrowSteps = [(-1, 0), (0, 1), (1, 0), (0, -1)];

/// Une flèche : la pointe et le corps qui la suit, coudé ou non.
/// En sortant, le corps suit la pointe comme un serpent : seule la route
/// devant la pointe doit être libre.
class Arrow {
  const Arrow({required this.id, required this.cells, required this.dir});

  final int id;

  /// Cases occupées, la pointe en premier.
  final List<int> cells;
  final int dir;

  int get head => cells.first;
}

class ArrowsPuzzle {
  const ArrowsPuzzle({
    required this.size,
    required this.arrows,
    required this.heights,
    this.relief = false,
  });

  final int size;
  final List<Arrow> arrows;

  /// Nombre de cubes empilés sur chaque case (0 : pas de case).
  /// À plat, toutes les cases valent 1.
  final List<int> heights;

  /// Plateau en relief : un volume de cubes, vu en isométrie.
  final bool relief;

  List<bool> get mask => [for (final h in heights) h > 0];

  /// Hauteur sous un point de la grille : celle de la case la plus proche,
  /// 0 hors du volume.
  double height(double row, double col) {
    if (!relief) return 0;
    final r = row.round(), c = col.round();
    if (r < 0 || c < 0 || r >= size || c >= size) return 0;
    return heights[r * size + c].toDouble();
  }
}

abstract final class ArrowsEngine {
  static ArrowsPuzzle generate(GameSession session) => generateWith(
    Prng(session.seed),
    session.difficulty,
    relief: session.variant == 'relief',
  );

  /// Même taille à plat ou en relief : en isométrie, les cases sont déjà
  /// plus petites à l'écran.
  static int sizeFor(Difficulty d, {bool relief = false}) => switch (d) {
    Difficulty.easy => 5,
    Difficulty.medium => 6,
    Difficulty.hard => 7,
    Difficulty.expert => 8,
  };

  static int maxLength(Difficulty d) => switch (d) {
    Difficulty.easy => 3,
    Difficulty.medium => 4,
    Difficulty.hard => 5,
    Difficulty.expert => 6,
  };

  /// Volumes en cubes, vus par l'angle (ligne 0, colonne 0 en haut de
  /// l'écran). Le terrain ne fait que monter vers le fond : une case n'est
  /// jamais plus haute que celle derrière elle, et d'une case à sa voisine on
  /// change d'un étage au plus. Rien ne masque donc une case plus éloignée.
  /// Renvoie le nombre de cubes de chaque case (0 : pas de case).
  static List<int> cubeShape(int n, Prng rng) {
    final shape = rng.nextInt(5);
    int h(int r, int c) => switch (shape) {
      // Escalier en diagonale, vers le coin du fond.
      0 => 1 + ((2 * n - 2 - r - c) * 3) ~/ (2 * n - 1),
      // Terrasses en L autour du coin du fond.
      1 =>
        1 +
            (math.max(r, c) < (2 * n) ~/ 3 ? 1 : 0) +
            (math.max(r, c) < n ~/ 3 ? 1 : 0),
      // Gradins le long des lignes.
      2 => 1 + ((n - 1 - r) * 3) ~/ n,
      // Gradins le long des colonnes.
      3 => 1 + ((n - 1 - c) * 3) ~/ n,
      // Deux marches croisées.
      _ => 1 + (r < n ~/ 2 ? 1 : 0) + (c < n ~/ 2 ? 1 : 0),
    };
    final heights = [for (var i = 0; i < n * n; i++) h(i ~/ n, i % n)];
    // Quelques coins en moins pour briser le carré (jamais celui du fond).
    for (final corner in [n - 1, n * (n - 1), n * n - 1]) {
      if (rng.nextDouble() < 0.5) heights[corner] = 0;
    }
    return heights;
  }

  /// Construction à rebours : chaque flèche ajoutée a la voie libre au moment
  /// où on la pose. Les retirer dans l'ordre inverse résout donc toujours le
  /// plateau.
  static ArrowsPuzzle generateWith(
    Prng rng,
    Difficulty difficulty, {
    bool relief = false,
  }) {
    final n = sizeFor(difficulty, relief: relief);
    final heights = relief ? cubeShape(n, rng) : List.filled(n * n, 1);
    final mask = [for (final h in heights) h > 0];
    final cellsInMask = mask.where((m) => m).length;
    final maxLen = maxLength(difficulty);
    final occupied = List<int>.filled(n * n, -1);
    final arrows = <Arrow>[];
    var fails = 0;
    final target = (cellsInMask * 0.82).round();
    var filled = 0;
    while (filled < target && fails < 4000) {
      final head = rng.nextInt(n * n);
      final dir = rng.nextInt(4);
      if (!mask[head] ||
          occupied[head] != -1 ||
          !isClear(n, occupied, head, dir)) {
        fails++;
        continue;
      }
      // Les longues flèches d'abord, les courtes pour combler.
      final len = math.max(1, rng.range(1, maxLen) - (fails > 1500 ? 2 : 0));
      final cells = _body(n, mask, occupied, head, dir, len, rng);
      if (cells == null) {
        fails++;
        continue;
      }
      final arrow = Arrow(id: arrows.length, cells: cells, dir: dir);
      arrows.add(arrow);
      for (final c in cells) {
        occupied[c] = arrow.id;
      }
      filled += cells.length;
    }
    return ArrowsPuzzle(
      size: n,
      arrows: arrows,
      heights: heights,
      relief: relief,
    );
  }

  /// Corps de la flèche : la case juste derrière la pointe est dans l'axe,
  /// les suivantes tournent au hasard.
  static List<int>? _body(
    int n,
    List<bool> mask,
    List<int> occupied,
    int head,
    int dir,
    int len,
    Prng rng,
  ) {
    final cells = [head];
    // Le corps ne doit jamais repasser devant sa propre pointe.
    final ray = <int>{};
    final (hr, hc) = arrowSteps[dir];
    for (
      var r = head ~/ n + hr, c = head % n + hc;
      r >= 0 && r < n && c >= 0 && c < n;
      r += hr, c += hc
    ) {
      ray.add(r * n + c);
    }
    bool open(int r, int c) =>
        !ray.contains(r * n + c) &&
        r >= 0 &&
        r < n &&
        c >= 0 &&
        c < n &&
        mask[r * n + c] &&
        occupied[r * n + c] == -1 &&
        !cells.contains(r * n + c);
    var back = (dir + 2) % 4;
    for (var k = 1; k < len; k++) {
      final last = cells.last;
      final r = last ~/ n, c = last % n;
      // Le premier pas suit l'axe ; ensuite on garde souvent la direction.
      final options = k == 1
          ? [back]
          : rng.nextDouble() < 0.5
          ? [back, (back + 1) % 4, (back + 3) % 4]
          : rng.shuffled([back, (back + 1) % 4, (back + 3) % 4]);
      var moved = false;
      for (final d in options) {
        final (dr, dc) = arrowSteps[d];
        if (open(r + dr, c + dc)) {
          cells.add((r + dr) * n + c + dc);
          back = d;
          moved = true;
          break;
        }
      }
      if (!moved) break;
    }
    return cells;
  }

  /// Rien entre la pointe et le bord ?
  static bool isClear(int n, List<int> occupied, int head, int dir) =>
      blocker(n, occupied, head, dir) == -1;

  /// Première flèche devant la pointe (-1 si aucune).
  static int blocker(int n, List<int> occupied, int head, int dir) {
    final (dr, dc) = arrowSteps[dir];
    var r = head ~/ n + dr, c = head % n + dc;
    while (r >= 0 && r < n && c >= 0 && c < n) {
      final id = occupied[r * n + c];
      if (id != -1) return id;
      r += dr;
      c += dc;
    }
    return -1;
  }
}
