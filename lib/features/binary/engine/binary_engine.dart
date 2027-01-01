import 'dart:typed_data';

import '../../../core/engine/difficulty.dart';
import '../../../core/engine/game_session.dart';
import '../../../core/seed/prng.dart';

/// Symboles d'une case : 0 vide, 1 soleil, 2 lune.
const sun = 1;
const moon = 2;

/// Contrainte entre deux cases voisines : 0 aucune, 1 « = » (même symbole),
/// 2 « × » (symboles différents).
const signSame = 1;
const signDiff = 2;

class BinaryPuzzle {
  const BinaryPuzzle({
    required this.size,
    required this.solution,
    required this.givens,
    required this.hSigns,
    required this.vSigns,
  });

  final int size;

  /// Grille complète.
  final List<int> solution;

  /// Indices de départ (0 : case à remplir).
  final List<int> givens;

  /// Signes entre (r, c) et (r, c+1) : index `r * (size - 1) + c`.
  final List<int> hSigns;

  /// Signes entre (r, c) et (r+1, c) : index `r * size + c`.
  final List<int> vSigns;

  bool get hasSigns => hSigns.any((s) => s != 0) || vSigns.any((s) => s != 0);
}

/// Règles du jeu, partagées par le générateur, le solveur et l'interface.
class BinaryRules {
  const BinaryRules(this.size, this.hSigns, this.vSigns);

  final int size;
  final List<int> hSigns;
  final List<int> vSigns;

  int get half => size ~/ 2;

  int _sign(int a, int b) {
    // a et b sont voisins : a avant b (à gauche ou au-dessus).
    final horizontal = b == a + 1;
    return horizontal ? hSigns[(a ~/ size) * (size - 1) + a % size] : vSigns[a];
  }

  bool _signOk(List<int> g, int a, int b) {
    if (g[a] == 0 || g[b] == 0) return true;
    return switch (_sign(a, b)) {
      signSame => g[a] == g[b],
      signDiff => g[a] != g[b],
      _ => true,
    };
  }

  /// Cases (indices) d'une ligne ou colonne : [axis] 0 ligne, 1 colonne.
  List<int> line(int axis, int k) => [
    for (var j = 0; j < size; j++) axis == 0 ? k * size + j : j * size + k,
  ];

  /// Peut-on poser [v] en [i] sans enfreindre une règle (les autres cases
  /// pouvant rester vides) ?
  bool canPlace(List<int> g, int i, int v) {
    final r = i ~/ size, c = i % size;
    final old = g[i];
    g[i] = v;
    var ok = true;
    for (var axis = 0; axis < 2 && ok; axis++) {
      final pos = axis == 0 ? c : r;
      final step = axis == 0 ? 1 : size;
      bool same(int p) => p >= 0 && p < size && g[i + (p - pos) * step] == v;
      if ((same(pos - 2) && same(pos - 1)) ||
          (same(pos - 1) && same(pos + 1)) ||
          (same(pos + 1) && same(pos + 2))) {
        ok = false;
        break;
      }
      final cells = line(axis, axis == 0 ? r : c);
      var count = 0, filled = 0;
      for (final x in cells) {
        if (g[x] == v) count++;
        if (g[x] != 0) filled++;
      }
      if (count > half) {
        ok = false;
      } else if (filled == size && _duplicate(g, axis, axis == 0 ? r : c)) {
        ok = false;
      }
    }
    if (ok) {
      if (c > 0 && !_signOk(g, i - 1, i)) ok = false;
      if (c < size - 1 && !_signOk(g, i, i + 1)) ok = false;
      if (r > 0 && !_signOk(g, i - size, i)) ok = false;
      if (r < size - 1 && !_signOk(g, i, i + size)) ok = false;
    }
    g[i] = old;
    return ok;
  }

  /// La ligne (ou colonne) [k], pleine, est-elle identique à une autre pleine ?
  bool _duplicate(List<int> g, int axis, int k) {
    final mine = line(axis, k);
    for (var o = 0; o < size; o++) {
      if (o == k) continue;
      final other = line(axis, o);
      var equal = true;
      for (var j = 0; j < size; j++) {
        if (g[other[j]] == 0 || g[other[j]] != g[mine[j]]) {
          equal = false;
          break;
        }
      }
      if (equal) return true;
    }
    return false;
  }

  /// Cases qui enfreignent une règle dans l'état courant.
  Set<int> conflicts(List<int> g) {
    final bad = <int>{};
    for (var axis = 0; axis < 2; axis++) {
      for (var k = 0; k < size; k++) {
        final cells = line(axis, k);
        for (var j = 0; j + 2 < size; j++) {
          final v = g[cells[j]];
          if (v != 0 && v == g[cells[j + 1]] && v == g[cells[j + 2]]) {
            bad.addAll([cells[j], cells[j + 1], cells[j + 2]]);
          }
        }
        for (final v in [sun, moon]) {
          final of = [
            for (final x in cells)
              if (g[x] == v) x,
          ];
          if (of.length > half) bad.addAll(of);
        }
        if (cells.every((x) => g[x] != 0) && _duplicate(g, axis, k)) {
          bad.addAll(cells);
        }
      }
    }
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final i = r * size + c;
        if (c < size - 1 && !_signOk(g, i, i + 1)) bad.addAll([i, i + 1]);
        if (r < size - 1 && !_signOk(g, i, i + size)) bad.addAll([i, i + size]);
      }
    }
    return bad;
  }

  /// Valeurs possibles pour la case vide [i].
  List<int> candidates(List<int> g, int i) => [
    for (final v in [sun, moon])
      if (canPlace(g, i, v)) v,
  ];

  /// Compte les grilles complètes compatibles avec [start] (jusqu'à [limit]).
  ///
  /// [maxNodes] borne l'effort (de façon déterministe, sans horloge : le défi
  /// du jour reste le même pour tous) ; au-delà, on répond [limit], c'est-à-dire
  /// « grille jugée ambiguë ».
  int countSolutions(List<int> start, {int limit = 2, int? maxNodes}) {
    final g = _SearchGrid(this, start);
    final cells = g.cells;
    var count = 0;
    var nodes = 0;
    void rec() {
      if (count >= limit) return;
      if (maxNodes != null && ++nodes > maxNodes) {
        count = limit;
        return;
      }
      var best = -1;
      var bestCands = 0;
      for (var i = 0; i < cells.length; i++) {
        if (cells[i] != 0) continue;
        final cands = g.candidates(i);
        if (cands == 0) return;
        if (best == -1 || (cands != 3 && bestCands == 3)) {
          best = i;
          bestCands = cands;
          if (cands != 3) break;
        }
      }
      if (best == -1) {
        count++;
        return;
      }
      for (var v = sun; v <= moon; v++) {
        if (bestCands & v == 0) continue;
        g.set(best, v);
        rec();
        g.clear(best);
        if (count >= limit) break;
      }
    }

    rec();
    return count;
  }
}

/// Grille de recherche : mêmes règles que [BinaryRules.canPlace], mais chaque
/// ligne et colonne est tenue à jour dans un masque de bits par symbole, pour
/// répondre sans la relire (la génération pose la question des milliers de
/// fois).
class _SearchGrid {
  _SearchGrid(this.rules, List<int> start)
    : size = rules.size,
      cells = Uint8List(start.length),
      _masks = Uint16List(4 * rules.size) {
    for (var i = 0; i < start.length; i++) {
      if (start[i] != 0) set(i, start[i]);
    }
  }

  final BinaryRules rules;
  final int size;
  final Uint8List cells;

  /// Masques, par file (lignes puis colonnes) : deux par file, un par symbole.
  final Uint16List _masks;

  /// Pose [v] dans la case vide [i].
  void set(int i, int v) {
    final r = i ~/ size, c = i % size;
    cells[i] = v;
    _masks[2 * r + v - 1] |= 1 << c;
    _masks[2 * (size + c) + v - 1] |= 1 << r;
  }

  /// Vide la case [i].
  void clear(int i) {
    final r = i ~/ size, c = i % size, v = cells[i];
    cells[i] = 0;
    _masks[2 * r + v - 1] &= ~(1 << c);
    _masks[2 * (size + c) + v - 1] &= ~(1 << r);
  }

  /// Symboles possibles dans la case vide [i] : bit 1 soleil, bit 2 lune.
  int candidates(int i) {
    final r = i ~/ size, c = i % size;
    return (_fits(i, r, c, sun) ? sun : 0) | (_fits(i, r, c, moon) ? moon : 0);
  }

  bool _fits(int i, int r, int c, int v) =>
      _lineFits(0, r, c, v) &&
      _lineFits(size, c, r, v) &&
      (c == 0 || _signFits(rules.hSigns[r * (size - 1) + c - 1], i - 1, v)) &&
      (c == size - 1 ||
          _signFits(rules.hSigns[r * (size - 1) + c], i + 1, v)) &&
      (r == 0 || _signFits(rules.vSigns[i - size], i - size, v)) &&
      (r == size - 1 || _signFits(rules.vSigns[i], i + size, v));

  /// Règles de la file [first] + [k] avec [v] en [pos] : pas trois pareils à la
  /// suite, pas trop de [v], pas deux files pleines identiques.
  bool _lineFits(int first, int k, int pos, int v) {
    final at = 2 * (first + k);
    final mine = _masks[at + v - 1] | 1 << pos;
    // Il n'y avait pas de suite de trois sans ce symbole : inutile de regarder
    // ailleurs que juste autour.
    final near = mine << 2 >> pos & 31;
    if (near & 7 == 7 || near & 14 == 14 || near & 28 == 28) return false;
    if (_bitCount(mine) > rules.half) return false;
    final full = (1 << size) - 1;
    final other = _masks[at + 2 - v];
    if (mine | other != full) return true;
    for (var o = 0; o < size; o++) {
      if (o == k) continue;
      final line = 2 * (first + o);
      if (_masks[line + v - 1] == mine && _masks[line + 2 - v] == other) {
        return false;
      }
    }
    return true;
  }

  bool _signFits(int sign, int neighbor, int v) {
    final other = cells[neighbor];
    if (sign == 0 || other == 0) return true;
    return sign == signSame ? other == v : other != v;
  }

  static int _bitCount(int mask) {
    var left = mask, n = 0;
    while (left != 0) {
      left &= left - 1;
      n++;
    }
    return n;
  }
}

abstract final class BinaryEngine {
  static const variantSigns = 'signs';

  static BinaryPuzzle generate(GameSession session) => generateWith(
    Prng(session.seed),
    session.difficulty,
    signs: session.variant == variantSigns,
  );

  static int sizeFor(Difficulty d) => switch (d) {
    Difficulty.easy => 6,
    Difficulty.medium => 8,
    Difficulty.hard => 10,
    Difficulty.expert => 10,
  };

  /// Part de cases données visée (le générateur s'arrête quand il l'atteint,
  /// ou plus tôt quand retirer une case rendrait la grille ambiguë).
  static double _clueRatio(Difficulty d) => switch (d) {
    Difficulty.easy => 0.5,
    Difficulty.medium => 0.42,
    Difficulty.hard => 0.34,
    Difficulty.expert => 0.2,
  };

  static const _maxRefusals = 14;

  /// Effort maximal pour prouver l'unicité d'une grille allégée.
  static const _maxNodes = 500;

  static BinaryPuzzle generateWith(
    Prng rng,
    Difficulty difficulty, {
    bool signs = false,
  }) {
    final n = sizeFor(difficulty);
    final noSigns = BinaryRules(
      n,
      List.filled(n * (n - 1), 0),
      List.filled(n * n, 0),
    );
    final solution = _randomSolution(noSigns, rng);

    var h = List<int>.filled(n * (n - 1), 0);
    var v = List<int>.filled(n * n, 0);
    if (signs) {
      // Environ un tiers des paires voisines reçoivent leur signe.
      final pairs = <(bool, int)>[
        for (var r = 0; r < n; r++)
          for (var c = 0; c < n - 1; c++) (true, r * (n - 1) + c),
        for (var r = 0; r < n - 1; r++)
          for (var c = 0; c < n; c++) (false, r * n + c),
      ];
      rng.shuffle(pairs);
      for (final (horizontal, idx) in pairs.take(n * n ~/ 3)) {
        final a = horizontal ? (idx ~/ (n - 1)) * n + idx % (n - 1) : idx;
        final b = horizontal ? a + 1 : a + n;
        final s = solution[a] == solution[b] ? signSame : signDiff;
        if (horizontal) {
          h[idx] = s;
        } else {
          v[idx] = s;
        }
      }
    }
    final rules = BinaryRules(n, h, v);

    final givens = List<int>.of(solution);
    final ratio = _clueRatio(difficulty) * (signs ? 0.6 : 1);
    final target = (n * n * ratio).round();
    var clues = n * n;
    // Chaque retrait refusé coûte une recherche complète : après quelques
    // refus la grille est déjà quasi minimale, on s'arrête (sinon le niveau
    // Maître dépassait la demi-seconde).
    var refused = 0;
    for (final i in rng.shuffled(List.generate(n * n, (i) => i))) {
      if (clues <= target || refused >= _maxRefusals) break;
      final keep = givens[i];
      givens[i] = 0;
      if (rules.countSolutions(givens, maxNodes: _maxNodes) == 1) {
        clues--;
      } else {
        givens[i] = keep;
        refused++;
      }
    }
    return BinaryPuzzle(
      size: n,
      solution: solution,
      givens: givens,
      hSigns: h,
      vSigns: v,
    );
  }

  /// Grille complète aléatoire (recherche avec retours en arrière bornée).
  static List<int> _randomSolution(BinaryRules rules, Prng rng) {
    final n = rules.size;
    while (true) {
      final g = _SearchGrid(rules, List<int>.filled(n * n, 0));
      var budget = 4000;
      bool rec() {
        if (--budget < 0) return false;
        var best = -1;
        var bestCands = 0;
        final order = rng.shuffled(List.generate(n * n, (i) => i));
        for (final i in order) {
          if (g.cells[i] != 0) continue;
          final cands = g.candidates(i);
          if (cands == 0) return false;
          if (best == -1 || (cands != 3 && bestCands == 3)) {
            best = i;
            bestCands = cands;
          }
          if (cands != 3) break;
        }
        if (best == -1) return true;
        final values = [
          for (var v = sun; v <= moon; v++)
            if (bestCands & v != 0) v,
        ];
        rng.shuffle(values);
        for (final v in values) {
          g.set(best, v);
          if (rec()) return true;
          g.clear(best);
          if (budget < 0) break;
        }
        return false;
      }

      if (rec()) return List<int>.of(g.cells);
    }
  }
}
