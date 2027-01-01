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

  /// Une entrée par case travaillée : la case et son symbole d'avant. Les
  /// appuis successifs sur une même case ne forment qu'une entrée.
  final List<(int, int)> _undo = [];

  /// Case en cours de réglage (dernière entrée de [_undo]) : le joueur passe
  /// par « soleil » pour poser une lune, la faute attend donc [_settle].
  int? _open;

  /// Conflits déjà présents avant de toucher à [_open].
  Set<int> _calm = const {};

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
    if (_open != i) {
      _settle();
      _undo.add((i, cells[i]));
      _open = i;
      _calm = conflicts;
    }
    cells[i] = (cells[i] + 1) % 3;
    if (cells[i] == _undo.last.$2) {
      // Tour complet : rien à annuler.
      _undo.removeLast();
      _open = null;
    }
    final before = conflicts;
    conflicts = rules.conflicts(cells);
    lastChanged = i;
    hint = null;
    message = null;
    if (conflicts.difference(before).isNotEmpty) {
      // Signalé tout de suite, mais compté seulement par [_settle].
      Haptics.tick();
      say(_why());
    } else {
      Haptics.tap();
    }
    if (conflicts.isEmpty && !cells.contains(0)) win();
    notifyListeners();
  }

  /// Le joueur passe à autre chose : la case en cours est tenue pour posée, et
  /// compte une faute si elle a créé un conflit.
  void _settle() {
    if (_open == null) return;
    _open = null;
    if (conflicts.difference(_calm).isNotEmpty) loseLife();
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

  /// Rend à la dernière case travaillée son symbole d'avant. Une faute encore
  /// en attente est oubliée ; une faute comptée le reste.
  void undo() {
    if (!canUndo) return;
    final (i, previous) = _undo.removeLast();
    _open = null;
    cells[i] = previous;
    conflicts = rules.conflicts(cells);
    lastChanged = i;
    hint = null;
    message = null;
    Haptics.tick();
    notifyListeners();
  }

  @override
  int get fingerprint => gridHash([
    size,
    ...puzzle.givens,
    ...puzzle.solution,
    ...puzzle.hSigns,
    ...puzzle.vSigns,
  ]);

  @override
  Map<String, dynamic> saveState() => {
    'cells': List.of(cells),
    'undo': [
      for (final (i, v) in _undo) ...[i, v],
    ],
    // La faute en attente se retrouve à partir de la dernière entrée.
    'open': _open != null,
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final saved = List<int>.from(json['cells'] as List);
    final flat = List<int>.from(json['undo'] as List);
    final open = json['open'] as bool;
    bool symbol(int v) => v >= 0 && v <= 2;
    if (saved.length != cells.length ||
        !saved.every(symbol) ||
        flat.length.isOdd ||
        (open && flat.isEmpty)) {
      throw const FormatException('binaire');
    }
    for (var i = 0; i < saved.length; i++) {
      if (isGiven(i) && saved[i] != puzzle.givens[i]) {
        throw const FormatException('binaire : case donnée');
      }
    }
    final moves = [
      for (var k = 0; k < flat.length; k += 2) (flat[k], flat[k + 1]),
    ];
    if (moves.any(
      (m) => m.$1 < 0 || m.$1 >= saved.length || isGiven(m.$1) || !symbol(m.$2),
    )) {
      throw const FormatException('binaire : historique');
    }
    final bad = rules.conflicts(saved);
    if (bad.isEmpty && !saved.contains(0)) {
      throw const FormatException('binaire : partie finie');
    }
    final calm = open
        ? rules.conflicts(List.of(saved)..[moves.last.$1] = moves.last.$2)
        : const <int>{};
    cells.setAll(0, saved);
    conflicts = bad;
    _undo
      ..clear()
      ..addAll(moves);
    _open = open ? moves.last.$1 : null;
    _calm = calm;
  }

  @override
  void showHint() {
    if (!isOver) _settle();
    super.showHint();
  }

  @override
  Hint computeHint() {
    // Une case posée qui ne correspond pas à la solution, d'abord parmi
    // celles qui enfreignent visiblement une règle.
    final wrong = [
      for (var i = 0; i < cells.length; i++)
        if (cells[i] != 0 && cells[i] != puzzle.solution[i]) i,
    ];
    for (final i in wrong) {
      if (conflicts.contains(i)) {
        return Hint('Cette case enfreint une règle : retire-la ou change-la.', [
          i,
        ]);
      }
    }
    if (wrong.isNotEmpty) {
      return Hint(
        'Une case posée n’est pas la bonne, même si aucune règle '
        'n’est encore enfreinte.',
        [wrong.first],
      );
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
