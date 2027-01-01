import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/sudoku_engine.dart';
import '../engine/sudoku_rules.dart';
import '../engine/sudoku_solver.dart';

class SudokuController extends GameController {
  SudokuController(this.puzzle)
    : values = List<int>.of(puzzle.givens),
      notes = List<int>.filled(puzzle.spec.cellCount, 0),
      units = buildUnits(puzzle.spec) {
    peers = buildPeers(puzzle.spec, units);
    _solver = SudokuSolver(puzzle.spec);
  }

  final SudokuPuzzle puzzle;
  final List<int> values;

  /// Notes au crayon : bit (d - 1) pour le chiffre d.
  final List<int> notes;
  final List<SudokuUnit> units;
  late final List<List<int>> peers;
  late final SudokuSolver _solver;

  int? selected;
  int? errorCell;

  /// Chiffre refusé dans [errorCell] (pour l'animation d'erreur).
  int? errorDigit;

  /// Dernière case remplie, et compteurs qui permettent à l'interface de
  /// déclencher les animations de pose et d'erreur (un par événement).
  int? lastPlaced;
  int placeSeq = 0;
  int errorSeq = 0;

  /// Chiffre mis en surbrillance sur la grille et le pavé : celui de la case
  /// touchée, ou le dernier chiffre joué ou choisi au pavé.
  int? activeDigit;
  bool notesMode = false;

  /// Historique : une entrée par coup, faite de paires (case, notes d'avant).
  /// Seules des cases vides changent : annuler les vide et rend leurs notes.
  final List<List<int>> _undo = [];

  bool get canUndo => _undo.isNotEmpty && !isOver;
  SudokuSpec get spec => puzzle.spec;
  int get size => spec.size;
  bool isGiven(int cell) => puzzle.givens[cell] != 0;

  int remaining(int digit) => size - values.where((v) => v == digit).length;

  void select(int cell) {
    selected = cell;
    errorCell = null;
    errorDigit = null;
    if (values[cell] != 0) activeDigit = values[cell];
    notifyListeners();
  }

  void toggleNotes() {
    notesMode = !notesMode;
    notifyListeners();
  }

  void input(int digit) {
    final i = selected;
    if (isOver) return;
    if (i == null || values[i] != 0) {
      // Aucune case vide sélectionnée : le pavé sert à surligner un chiffre.
      activeDigit = activeDigit == digit ? null : digit;
      notifyListeners();
      return;
    }
    if (notesMode) {
      _undo.add([i, notes[i]]);
      notes[i] ^= 1 << (digit - 1);
      Haptics.tap();
      notifyListeners();
      return;
    }
    if (puzzle.solution[i] != digit) {
      // Le même chiffre refusé, retapé aussitôt, ne coûte pas deux fautes.
      final again = errorCell == i && errorDigit == digit;
      errorCell = i;
      errorDigit = digit;
      errorSeq++;
      Haptics.error();
      final why = isCompatible(values, peers, i, digit)
          ? 'Ce $digit ne tient pas : regarde ce que les cases voisines imposent.'
          : 'Ce $digit est déjà présent dans sa ligne, sa colonne ou sa zone.';
      again ? say(why) : loseLife(why);
      notifyListeners();
      return;
    }
    Haptics.tap();
    activeDigit = digit;
    final bit = 1 << (digit - 1);
    final entry = [i, notes[i]];
    values[i] = digit;
    lastPlaced = i;
    placeSeq++;
    notes[i] = 0;
    for (final p in peers[i]) {
      if (notes[p] & bit == 0) continue;
      entry.addAll([p, notes[p]]);
      notes[p] &= ~bit;
    }
    _undo.add(entry);
    errorCell = null;
    errorDigit = null;
    hint = null;
    message = null;
    if (!values.contains(0)) win();
    notifyListeners();
  }

  void erase() {
    final i = selected;
    if (isOver || i == null || notes[i] == 0) return;
    _undo.add([i, notes[i]]);
    notes[i] = 0;
    Haptics.tap();
    notifyListeners();
  }

  /// Annule le dernier coup (chiffre, note ou effacement) ; les vies et les
  /// fautes ne sont pas rendues.
  void undo() {
    if (!canUndo) return;
    final entry = _undo.removeLast();
    for (var k = 0; k < entry.length; k += 2) {
      values[entry[k]] = 0;
      notes[entry[k]] = entry[k + 1];
    }
    selected = entry.first;
    errorCell = null;
    errorDigit = null;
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
    ...spec.regions,
    spec.diagonals ? 1 : 0,
    spec.antiKnight ? 1 : 0,
  ]);

  @override
  Map<String, dynamic> saveState() => {
    'values': List.of(values),
    'notes': List.of(notes),
    'undo': [for (final entry in _undo) List.of(entry)],
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final v = List<int>.from(json['values'] as List);
    final m = List<int>.from(json['notes'] as List);
    final undo = [
      for (final entry in json['undo'] as List) List<int>.from(entry as List),
    ];
    bool isNotes(int bits) => bits >= 0 && bits < 1 << size;
    if (v.length != values.length ||
        m.length != notes.length ||
        !v.contains(0)) {
      throw const FormatException('sudoku');
    }
    for (var i = 0; i < v.length; i++) {
      // Un chiffre posé est toujours juste, et sa case n'a plus de notes.
      if (v[i] != puzzle.solution[i] && (v[i] != 0 || isGiven(i))) {
        throw const FormatException('sudoku : chiffre');
      }
      if (v[i] != 0 ? m[i] != 0 : !isNotes(m[i])) {
        throw const FormatException('sudoku : notes');
      }
    }
    for (final entry in undo) {
      if (entry.isEmpty || entry.length.isOdd) {
        throw const FormatException('sudoku : historique');
      }
      for (var k = 0; k < entry.length; k += 2) {
        final i = entry[k];
        if (i < 0 || i >= v.length || isGiven(i) || !isNotes(entry[k + 1])) {
          throw const FormatException('sudoku : historique');
        }
      }
    }
    values.setAll(0, v);
    notes.setAll(0, m);
    _undo
      ..clear()
      ..addAll(undo);
  }

  @override
  Hint computeHint() {
    // 1. Un seul chiffre possible dans une case.
    for (var i = 0; i < values.length; i++) {
      if (values[i] != 0) continue;
      final m = _solver.candidates(values, i);
      if (popCount(m) == 1) {
        selected = i;
        return Hint(
          'Les chiffres déjà présents autour de cette case ne laissent '
          "qu'une seule possibilité pour elle.",
          [i],
        );
      }
    }
    // 2. Un chiffre qui n'a plus qu'une place dans une unité.
    for (final unit in units) {
      for (var d = 1; d <= size; d++) {
        if (unit.cells.any((c) => values[c] == d)) continue;
        final spots = [
          for (final c in unit.cells)
            if (values[c] == 0 && isCompatible(values, peers, c, d)) c,
        ];
        if (spots.length == 1) {
          selected = spots.first;
          return Hint(
            'Dans cette ${unit.name}, le $d ne peut se placer qu’à un seul '
            'endroit : les autres cases sont bloquées.',
            unit.cells,
          );
        }
      }
    }
    // 3. Pas de déduction simple : on dévoile la case la plus contrainte.
    var best = -1, bestCount = 99;
    for (var i = 0; i < values.length; i++) {
      if (values[i] != 0) continue;
      final c = popCount(_solver.candidates(values, i));
      if (c < bestCount) {
        best = i;
        bestCount = c;
      }
    }
    selected = best;
    final digit = puzzle.solution[best];
    notesMode = false;
    input(digit);
    return Hint(
      'Pas de déduction directe. Cette case n’avait que $bestCount '
      'possibilités : c’était le $digit.',
      [best],
    );
  }
}
