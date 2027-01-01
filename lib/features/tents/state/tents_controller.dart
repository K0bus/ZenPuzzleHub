import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/tents_engine.dart';

/// Marque posée par le joueur sur une case sans arbre.
enum TentMark { none, tent, grass }

class TentsController extends GameController {
  TentsController(this.puzzle)
    : marks = List.filled(puzzle.size * puzzle.size, TentMark.none),
      super(maxLives: null);

  final TentsPuzzle puzzle;
  final List<TentMark> marks;

  /// Coups annulables : chaque entrée regroupe un appui ou un glissé.
  final List<List<(int, TentMark)>> _history = [];
  List<(int, TentMark)>? _stroke;
  TentMark? _strokeMark;

  int get size => puzzle.size;
  bool get canUndo => _history.isNotEmpty && !isOver;

  @override
  int get fingerprint => gridHash([
    size,
    for (final t in puzzle.trees) t ? 1 : 0,
    for (final t in puzzle.tents) t ? 1 : 0,
    ...puzzle.rowCounts,
    ...puzzle.colCounts,
  ]);

  @override
  Map<String, dynamic> saveState() {
    // Un trait pas encore terminé n'est pas gardé.
    final kept = List.of(marks);
    for (final (cell, prev) in (_stroke ?? const []).reversed) {
      kept[cell] = prev;
    }
    return {
      'marks': kept.map((m) => m.index).join(),
      'undo': [
        for (final s in _history)
          [
            for (final (cell, prev) in s) ...[cell, prev.index],
          ],
      ],
    };
  }

  @override
  void restoreState(Map<String, dynamic> json) {
    final saved = [
      for (final ch in (json['marks'] as String).split(''))
        TentMark.values[int.parse(ch)],
    ];
    if (saved.length != marks.length) throw const FormatException('marques');
    final strokes = <List<(int, TentMark)>>[
      for (final s in json['undo'] as List)
        [
          for (var i = 0; i < (s as List).length; i += 2)
            (s[i] as int, TentMark.values[s[i + 1] as int]),
        ],
    ];
    // Tout annuler doit ramener à la grille vide.
    final check = List.of(saved);
    for (final s in strokes.reversed) {
      for (final (cell, prev) in s.reversed) {
        check[cell] = prev;
      }
    }
    if (check.any((m) => m != TentMark.none)) {
      throw const FormatException('historique');
    }
    if (strokes.any((s) => s.any((e) => isTree(e.$1)))) {
      throw const FormatException('arbre');
    }
    marks.setAll(0, saved);
    _history
      ..clear()
      ..addAll(strokes);
  }

  bool isTree(int cell) => puzzle.trees[cell];

  Iterable<int> get tents sync* {
    for (var i = 0; i < marks.length; i++) {
      if (marks[i] == TentMark.tent) yield i;
    }
  }

  int rowTents(int r) => [
    for (var c = 0; c < size; c++)
      if (marks[r * size + c] == TentMark.tent) 1,
  ].length;

  int colTents(int c) => [
    for (var r = 0; r < size; r++)
      if (marks[r * size + c] == TentMark.tent) 1,
  ].length;

  /// Le nombre de tentes de la ligne [r] est atteint exactement.
  bool rowDone(int r) => rowTents(r) == puzzle.rowCounts[r];
  bool colDone(int c) => colTents(c) == puzzle.colCounts[c];
  bool rowOver(int r) => rowTents(r) > puzzle.rowCounts[r];
  bool colOver(int c) => colTents(c) > puzzle.colCounts[c];

  /// Tente qui en touche une autre ou qui n'a aucun arbre voisin : repérée
  /// en douceur, sans pénalité.
  bool hasConflict(int cell) {
    if (marks[cell] != TentMark.tent) return false;
    for (final t in tents) {
      if (TentsEngine.touching(t, cell, size)) return true;
    }
    return !TentsEngine.orthogonal(cell, size).any(isTree);
  }

  void _set(int cell, TentMark mark) {
    final prev = marks[cell];
    if (prev == mark) return;
    (_stroke ??= []).add((cell, prev));
    marks[cell] = mark;
  }

  void _commit() {
    if (_stroke != null && _stroke!.isNotEmpty) _history.add(_stroke!);
    _stroke = null;
    _strokeMark = null;
  }

  /// Appui : vide → tente → herbe → vide.
  void tap(int cell) {
    if (isOver || isTree(cell)) return;
    _set(cell, switch (marks[cell]) {
      TentMark.none => TentMark.tent,
      TentMark.tent => TentMark.grass,
      TentMark.grass => TentMark.none,
    });
    final placedTent = marks[cell] == TentMark.tent;
    _commit();
    message = null;
    hint = null;
    if (placedTent && hasConflict(cell)) {
      Haptics.tick();
    } else {
      Haptics.tap();
    }
    _checkWin();
    notifyListeners();
  }

  /// Début d'un glissé : sur une case vide, on sème de l'herbe ; sur de
  /// l'herbe, on l'efface.
  void dragStart(int cell) {
    if (isOver) return;
    _stroke = [];
    _strokeMark = null;
    dragOver(cell);
  }

  void dragOver(int cell) {
    if (isOver || _stroke == null || isTree(cell)) return;
    final cur = marks[cell];
    if (cur == TentMark.tent) return;
    _strokeMark ??= cur == TentMark.grass ? TentMark.none : TentMark.grass;
    if (cur == _strokeMark) return;
    _set(cell, _strokeMark!);
    Haptics.tap();
    message = null;
    hint = null;
    notifyListeners();
  }

  void dragEnd() {
    _commit();
    notifyListeners();
  }

  void undo() {
    // Un glissé encore en cours (second doigt) se termine ici.
    _commit();
    if (!canUndo) return;
    for (final (cell, prev) in _history.removeLast().reversed) {
      marks[cell] = prev;
    }
    message = null;
    hint = null;
    Haptics.tick();
    notifyListeners();
  }

  void _checkWin() {
    for (var i = 0; i < marks.length; i++) {
      if ((marks[i] == TentMark.tent) != puzzle.tents[i]) return;
    }
    win();
  }

  @override
  Hint computeHint() {
    // L'herbe du joueur sert aux déductions plus bas : elle doit être juste.
    for (var i = 0; i < marks.length; i++) {
      if (puzzle.tents[i] && marks[i] == TentMark.grass) {
        return Hint('Cette herbe occupe la place d’une tente.', [i]);
      }
    }
    final wrong = [
      for (final t in tents)
        if (!puzzle.tents[t]) t,
    ];
    final clash = [
      for (final t in tents)
        if (hasConflict(t)) t,
    ];
    if (clash.isNotEmpty) {
      return Hint(
        'Une tente en touche une autre, ou n’a aucun arbre à côté.',
        clash,
      );
    }
    for (var r = 0; r < size; r++) {
      if (rowOver(r)) {
        return Hint('Cette ligne a trop de tentes.', [
          for (var c = 0; c < size; c++)
            if (marks[r * size + c] == TentMark.tent) r * size + c,
        ]);
      }
    }
    for (var c = 0; c < size; c++) {
      if (colOver(c)) {
        return Hint('Cette colonne a trop de tentes.', [
          for (var r = 0; r < size; r++)
            if (marks[r * size + c] == TentMark.tent) r * size + c,
        ]);
      }
    }
    // Arbre qui n'a plus qu'une case possible.
    for (var i = 0; i < marks.length; i++) {
      if (!isTree(i)) continue;
      final open = [
        for (final o in TentsEngine.orthogonal(i, size))
          if (!isTree(o) && marks[o] != TentMark.grass) o,
      ];
      if (open.length == 1 && marks[open.first] != TentMark.tent) {
        return Hint(
          'Cet arbre n’a plus qu’une case libre à côté : sa tente y va.',
          [i, open.first],
        );
      }
    }
    if (wrong.isNotEmpty) {
      return Hint('Cette tente n’est pas à sa place.', wrong);
    }
    for (var i = 0; i < marks.length; i++) {
      if (puzzle.tents[i] && marks[i] != TentMark.tent) {
        return Hint(
          'Une tente se cache ici. Regarde les nombres de sa ligne et de sa '
          'colonne.',
          [i],
        );
      }
    }
    return const Hint('Retire les tentes en trop.');
  }
}
