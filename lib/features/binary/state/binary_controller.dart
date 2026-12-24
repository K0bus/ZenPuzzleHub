import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/binary_engine.dart';

/// Binaire : pas de vies, les règles enfreintes sont seulement signalées.
class BinaryController extends GameController {
  BinaryController(this.puzzle)
    : cells = List.of(puzzle.givens),
      rules = BinaryRules(puzzle.size, puzzle.hSigns, puzzle.vSigns),
      super(maxLives: null) {
    conflicts = rules.conflicts(cells);
  }

  final BinaryPuzzle puzzle;
  final BinaryRules rules;
  final List<int> cells;

  /// Cases qui enfreignent une règle (signalées en douceur).
  late Set<int> conflicts;

  /// Dernière case modifiée (pour l'animation).
  int? lastChanged;

  final List<(int, int)> _undo = [];

  int get size => puzzle.size;
  bool isGiven(int i) => puzzle.givens[i] != 0;
  bool get canUndo => _undo.isNotEmpty && !isOver;

  /// Vide → soleil → lune → vide.
  void tap(int i) {
    if (isOver) return;
    if (isGiven(i)) {
      Haptics.tick();
      say('Cette case est donnée : elle ne bouge pas.');
      notifyListeners();
      return;
    }
    _set(i, (cells[i] + 1) % 3);
  }

  void _set(int i, int value) {
    _undo.add((i, cells[i]));
    cells[i] = value;
    _after(i);
  }

  void _after(int i) {
    final before = conflicts;
    conflicts = rules.conflicts(cells);
    lastChanged = i;
    hint = null;
    message = null;
    if (conflicts.difference(before).isNotEmpty) {
      Haptics.error();
      loseLife(_why());
    } else {
      Haptics.tap();
    }
    if (conflicts.isEmpty && !cells.contains(0)) win();
    notifyListeners();
  }

  String _why() {
    final bad = conflicts.toList();
    for (final i in bad) {
      final v = cells[i];
      final r = i ~/ size, c = i % size;
      bool same(int dr, int dc) {
        final rr = r + dr, cc = c + dc;
        return rr >= 0 &&
            rr < size &&
            cc >= 0 &&
            cc < size &&
            cells[rr * size + cc] == v;
      }

      if ((same(0, 1) && same(0, 2)) ||
          (same(0, -1) && same(0, 1)) ||
          (same(0, -1) && same(0, -2)) ||
          (same(1, 0) && same(2, 0)) ||
          (same(-1, 0) && same(1, 0)) ||
          (same(-1, 0) && same(-2, 0))) {
        return 'Pas plus de deux symboles identiques à la suite.';
      }
    }
    return 'Autant de soleils que de lunes par ligne et par colonne, '
        'sans deux lignes identiques, et les signes respectés.';
  }

  void undo() {
    if (!canUndo) return;
    final (i, previous) = _undo.removeLast();
    cells[i] = previous;
    conflicts = rules.conflicts(cells);
    lastChanged = i;
    hint = null;
    message = null;
    Haptics.tick();
    notifyListeners();
  }

  @override
  Hint computeHint() {
    // Une case posée qui ne correspond pas à la solution.
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] != 0 && cells[i] != puzzle.solution[i]) {
        return Hint(
          conflicts.isEmpty
              ? 'Une case posée n’est pas la bonne, même si aucune règle '
                    'n’est encore enfreinte.'
              : 'Cette case enfreint une règle : retire-la ou change-la.',
          [if (conflicts.contains(i) || conflicts.isEmpty) i],
        );
      }
    }
    // Une case où un seul symbole est possible.
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] != 0) continue;
      final cands = rules.candidates(cells, i);
      if (cands.length == 1) {
        return Hint(
          'Ici, ${cands.first == sun ? 'une lune' : 'un soleil'} '
          'enfreindrait une règle : ce ne peut être '
          'que ${cands.first == sun ? 'un soleil' : 'une lune'}.',
          [i],
        );
      }
    }
    final i = cells.indexOf(0);
    if (i == -1) {
      return const Hint('La grille est pleine : vérifie les règles.');
    }
    return Hint(
      'Pas de déduction directe. Cette case est '
      '${puzzle.solution[i] == sun ? 'un soleil' : 'une lune'}.',
      [i],
    );
  }
}
