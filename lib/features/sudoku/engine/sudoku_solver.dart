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
    _search(List<int>.of(grid));
    return _aborted ? -1 : _count;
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
    for (var i = 0; i < g.length; i++) {
      if (g[i] != 0) continue;
      final m = candidates(g, i);
      final c = _popCount(m);
      if (c == 0) return false;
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
      g[best] = d;
      if (_search(g)) {
        g[best] = 0;
        return true;
      }
    }
    g[best] = 0;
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
