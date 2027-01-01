import 'dart:typed_data';

import '../../../core/seed/prng.dart';
import 'sudoku_rules.dart';

/// Solveur par retour arrière (case la plus contrainte d'abord).
class SudokuSolver {
  SudokuSolver(this.spec)
    : peers = buildPeers(spec),
      _full = (1 << spec.size) - 1;

  final SudokuSpec spec;
  final List<List<int>> peers;
  final int _full;

  /// Chiffres déjà posés par unité : lignes, colonnes, zones, puis les deux
  /// diagonales.
  late final Uint16List _used = Uint16List(3 * spec.size + 2);
  final List<int> _empty = [];

  /// Cases vues seulement par un saut de cavalier (hors de toute unité).
  late final List<List<int>> _jumps = [
    for (var i = 0; i < spec.cellCount; i++)
      if (spec.antiKnight)
        [
          for (final p in peers[i])
            if (p ~/ spec.size != i ~/ spec.size &&
                p % spec.size != i % spec.size &&
                spec.regions[p] != spec.regions[i])
              p,
        ]
      else
        const [],
  ];

  int _count = 0;
  int _nodes = 0;
  int _limit = 2;
  int _maxNodes = 0;
  bool _aborted = false;
  Prng? _rng;
  List<int>? _out;

  int candidates(List<int> grid, int cell) {
    var used = 0;
    for (final p in peers[cell]) {
      final v = grid[p];
      if (v > 0) used |= 1 << (v - 1);
    }
    return _full & ~used;
  }

  /// Compte les solutions jusqu'à [limit]. Renvoie -1 si le budget de
  /// recherche est épuisé avant de conclure. La première solution trouvée est
  /// copiée dans [out]. Avec [rng], l'ordre des chiffres est aléatoire.
  int countSolutions(
    List<int> grid, {
    int limit = 2,
    int maxNodes = 200000,
    Prng? rng,
    List<int>? out,
  }) {
    _count = 0;
    _nodes = 0;
    _limit = limit;
    _maxNodes = maxNodes;
    _aborted = false;
    _rng = rng;
    _out = out;
    final g = List<int>.of(grid);
    _load(g);
    _search(g);
    return _aborted ? -1 : _count;
  }

  /// Prépare les masques de la grille et la liste de ses cases vides.
  void _load(List<int> g) {
    _used.fillRange(0, _used.length, 0);
    _empty.clear();
    for (var i = 0; i < g.length; i++) {
      if (g[i] == 0) {
        _empty.add(i);
      } else {
        _toggle(i, 1 << (g[i] - 1), on: true);
      }
    }
  }

  /// Ajoute (ou retire) le chiffre [bit] de toutes les unités de [cell].
  void _toggle(int cell, int bit, {required bool on}) {
    final n = spec.size;
    final r = cell ~/ n, c = cell % n;
    void unit(int u) => on ? _used[u] |= bit : _used[u] &= ~bit;
    unit(r);
    unit(n + c);
    unit(2 * n + spec.regions[cell]);
    if (spec.diagonals) {
      if (r == c) unit(3 * n);
      if (r + c == n - 1) unit(3 * n + 1);
    }
  }

  /// Comme [candidates], lu dans les masques au lieu de relire les cases.
  int _open(List<int> g, int cell) {
    final n = spec.size;
    final r = cell ~/ n, c = cell % n;
    var used = _used[r] | _used[n + c] | _used[2 * n + spec.regions[cell]];
    if (spec.diagonals) {
      if (r == c) used |= _used[3 * n];
      if (r + c == n - 1) used |= _used[3 * n + 1];
    }
    for (final p in _jumps[cell]) {
      if (g[p] != 0) used |= 1 << (g[p] - 1);
    }
    return _full & ~used;
  }

  /// Renvoie vrai pour interrompre la recherche.
  bool _search(List<int> g) {
    if (++_nodes > _maxNodes) {
      _aborted = true;
      return true;
    }
    var best = -1;
    var bestMask = 0;
    var bestCount = 99;
    for (final i in _empty) {
      if (g[i] != 0) continue;
      final m = _open(g, i);
      if (m == 0) return false;
      final c = _popCount(m);
      if (c < bestCount) {
        best = i;
        bestMask = m;
        bestCount = c;
        if (c == 1) break;
      }
    }
    if (best < 0) {
      _count++;
      if (_count == 1 && _out != null) _out!.setAll(0, g);
      return _count >= _limit;
    }
    final digits = [
      for (var d = 1; d <= spec.size; d++)
        if (bestMask & (1 << (d - 1)) != 0) d,
    ];
    _rng?.shuffle(digits);
    for (final d in digits) {
      final bit = 1 << (d - 1);
      g[best] = d;
      _toggle(best, bit, on: true);
      final stop = _search(g);
      _toggle(best, bit, on: false);
      g[best] = 0;
      if (stop) return true;
    }
    return false;
  }
}

int _popCount(int m) {
  var c = 0;
  while (m != 0) {
    m &= m - 1;
    c++;
  }
  return c;
}

int popCount(int m) => _popCount(m);
