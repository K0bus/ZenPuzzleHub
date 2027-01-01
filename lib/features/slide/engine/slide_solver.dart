import 'dart:typed_data';

import 'slide_engine.dart';

/// Solveur du taquin, pour l'indice.
///
/// Déterministe et borné en nœuds (jamais en temps) : la même position donne
/// toujours le même plan.
abstract final class SlideSolver {
  /// Suite de cases à toucher pour ranger [tiles] (vide si déjà rangé), ou
  /// `null` si la position est impossible.
  ///
  /// Les pas de même direction sont regroupés : toucher la tuile la plus
  /// éloignée fait avancer toute la file d'un coup.
  static List<int>? solve(List<int> tiles, int n) {
    if (!SlideEngine.isSolvable(tiles, n)) return null;
    return _touches(steps(tiles, n), tiles.indexOf(0));
  }

  /// Pas élémentaires (nouvelles cases du vide) menant à l'état résolu.
  /// Optimal en 3×3.
  static List<int> steps(List<int> tiles, int n) {
    final free = Uint8List(n * n)..fillRange(0, n * n, 1);
    if (n <= 3) return _Ida(tiles, n, free).run()!;
    // Position proche de la fin : chemin optimal. Sinon, résolution par
    // étapes, toujours possible, ou chemin plus court si on en trouve un vite.
    final best = _Ida(tiles, n, free, limit: 4000).run();
    if (best != null) return best;
    final staged = _staged(tiles, n);
    final direct = _Ida(
      tiles,
      n,
      free,
      weight: 2,
      limit: n == 4 ? 20000 : 8000,
    ).run();
    return direct != null && direct.length < staged.length ? direct : staged;
  }

  static List<int> _touches(List<int> steps, int blank) {
    final out = <int>[];
    var at = blank, last = 0;
    for (final to in steps) {
      if (to - at == last) {
        out.last = to;
      } else {
        out.add(to);
      }
      last = to - at;
      at = to;
    }
    return out;
  }

  /// Range la rangée du haut puis la colonne de gauche, jusqu'à ce qu'il ne
  /// reste qu'un carré 3×3, résolu de façon optimale.
  static List<int> _staged(List<int> start, int n) {
    final tiles = Uint8List.fromList(start);
    final free = Uint8List(n * n)..fillRange(0, n * n, 1);
    final path = <int>[];
    void place(List<int> cells) {
      // Par deux depuis la fin : les deux dernières d'une file se placent
      // forcément ensemble.
      var i = 0;
      while (i < cells.length) {
        final take = (cells.length - i).isOdd ? 1 : 2;
        final group = cells.sublist(i, i + take);
        path.addAll(_bring(tiles, n, free, group));
        for (final cell in group) {
          free[cell] = 0;
        }
        i += take;
      }
    }

    for (var k = 0; n - k > 3; k++) {
      place([for (var c = k; c < n; c++) k * n + c]);
      place([for (var r = k + 1; r < n; r++) r * n + k]);
    }
    return path..addAll(_Ida(tiles, n, free).run()!);
  }

  /// Plus court chemin amenant une ou deux tuiles à leurs places [goals], sans
  /// toucher aux cases verrouillées. Joue le chemin dans [tiles].
  static List<int> _bring(
    Uint8List tiles,
    int n,
    Uint8List free,
    List<int> goals,
  ) {
    final cells = n * n;
    final pair = goals.length == 2;
    final ga = goals.first, gb = pair ? goals.last : 0;
    // État : vide, tuile a, tuile b (0 s'il n'y en a qu'une).
    final from = Int32List(cells * cells * cells);
    final first =
        (tiles.indexOf(0) * cells + tiles.indexOf(ga + 1)) * cells +
        (pair ? tiles.indexOf(gb + 1) : 0);
    from[first] = -1;
    final queue = <int>[first];
    final near = _near(n);
    for (var head = 0; head < queue.length; head++) {
      final s = queue[head];
      final blank = s ~/ (cells * cells), a = s ~/ cells % cells, b = s % cells;
      if (a == ga && b == gb) {
        final path = <int>[];
        for (var at = s; at != first; at = from[at] - 1) {
          path.add(at ~/ (cells * cells));
        }
        final steps = path.reversed.toList();
        var hole = tiles.indexOf(0);
        for (final to in steps) {
          tiles[hole] = tiles[to];
          tiles[to] = 0;
          hole = to;
        }
        return steps;
      }
      for (final to in near[blank]) {
        if (free[to] == 0) continue;
        final next =
            (to * cells + (a == to ? blank : a)) * cells +
            (pair && b == to ? blank : b);
        if (from[next] != 0) continue;
        from[next] = s + 1;
        queue.add(next);
      }
    }
    throw StateError('étape impossible');
  }

  static List<List<int>> _near(int n) => [
    for (var i = 0; i < n * n; i++) SlideEngine.neighbors(i, n),
  ];
}

/// IDA* : distance de Manhattan et conflits linéaires, multipliés par
/// [weight] (1 : chemin optimal). Abandonne au-delà de [limit] nœuds.
class _Ida {
  _Ida(List<int> tiles, this.n, this.free, {this.weight = 1, this.limit})
    : t = Uint8List.fromList(tiles),
      near = SlideSolver._near(n),
      lines = Int32List(2 * n) {
    for (var i = 0; i < t.length; i++) {
      manhattan += _distance(t[i], i);
    }
    for (var l = 0; l < 2 * n; l++) {
      lines[l] = _conflict(l);
      conflicts += lines[l];
    }
  }

  final int n;
  final Uint8List t;
  final Uint8List free;
  final int weight;
  final int? limit;
  final List<List<int>> near;

  /// Surcoût de chaque ligne (0..n-1) et colonne (n..2n-1).
  final Int32List lines;
  int manhattan = 0;
  int conflicts = 0;
  int nodes = 0;
  final List<int> path = [];

  static const _found = -1;
  static const _aborted = -2;

  List<int>? run() {
    final blank = t.indexOf(0);
    var bound = weight * (manhattan + conflicts);
    while (true) {
      final next = _dfs(blank, -1, 0, bound);
      if (next == _found) return path;
      if (next == _aborted) return null;
      bound = next;
    }
  }

  int _dfs(int blank, int previous, int depth, int bound) {
    final h = manhattan + conflicts;
    final f = depth + weight * h;
    if (f > bound) return f;
    if (h == 0) return _found;
    if (limit != null && ++nodes > limit!) return _aborted;
    var least = 1 << 30;
    for (final to in near[blank]) {
      if (to == previous || free[to] == 0) continue;
      final tile = t[to];
      // Un pas horizontal ne change l'ordre que dans deux colonnes, un pas
      // vertical que dans deux lignes.
      final flat = to ~/ n == blank ~/ n;
      final la = flat ? n + to % n : to ~/ n;
      final lb = flat ? n + blank % n : blank ~/ n;
      final m = manhattan, k = conflicts, ka = lines[la], kb = lines[lb];
      manhattan += _distance(tile, blank) - _distance(tile, to);
      t[blank] = tile;
      t[to] = 0;
      lines[la] = _conflict(la);
      lines[lb] = _conflict(lb);
      conflicts += lines[la] + lines[lb] - ka - kb;
      path.add(to);
      final r = _dfs(to, blank, depth + 1, bound);
      if (r < 0) return r;
      path.removeLast();
      t[to] = tile;
      t[blank] = 0;
      lines[la] = ka;
      lines[lb] = kb;
      manhattan = m;
      conflicts = k;
      if (r < least) least = r;
    }
    return least;
  }

  int _distance(int tile, int at) {
    if (tile == 0) return 0;
    final goal = tile - 1;
    return (goal ~/ n - at ~/ n).abs() + (goal % n - at % n).abs();
  }

  /// Deux pas de plus par tuile à sortir de la file pour que les autres, déjà
  /// dans leur bonne ligne ou colonne, soient dans l'ordre.
  int _conflict(int line) {
    final row = line < n;
    var home = 0, longest = 0;
    // Plus longue suite croissante ; `ends` empile (but, longueur) en base 64.
    var goals = 0, lengths = 0;
    for (var k = 0; k < n; k++) {
      final tile = t[row ? line * n + k : k * n + line - n];
      if (tile == 0) continue;
      final goal = tile - 1;
      if ((row ? goal ~/ n : goal % n + n) != line) continue;
      final rank = row ? goal % n : goal ~/ n;
      var best = 1;
      for (var j = 0; j < home; j++) {
        if (goals >> (4 * j) & 15 < rank) {
          final len = (lengths >> (4 * j) & 15) + 1;
          if (len > best) best = len;
        }
      }
      goals |= rank << (4 * home);
      lengths |= best << (4 * home);
      if (best > longest) longest = best;
      home++;
    }
    return 2 * (home - longest);
  }
}
