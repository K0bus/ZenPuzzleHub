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
      if (values[i] != 0) return;
      notes[i] ^= 1 << (digit - 1);
      Haptics.tap();
      notifyListeners();
      return;
    }
    if (puzzle.solution[i] != digit) {
      errorCell = i;
      errorDigit = digit;
      errorSeq++;
      Haptics.error();
      loseLife(
        isCompatible(values, peers, i, digit)
            ? 'Ce $digit ne tient pas : regarde ce que les cases voisines imposent.'
            : 'Ce $digit est déjà présent dans sa ligne, sa colonne ou sa zone.',
      );
      notifyListeners();
      return;
    }
    Haptics.tap();
    activeDigit = digit;
    values[i] = digit;
    lastPlaced = i;
    placeSeq++;
    notes[i] = 0;
    for (final p in peers[i]) {
      notes[p] &= ~(1 << (digit - 1));
    }
    errorCell = null;
    errorDigit = null;
    hint = null;
    message = null;
    if (!values.contains(0)) win();
    notifyListeners();
  }

  void erase() {
    final i = selected;
    if (isOver || i == null || isGiven(i)) return;
    notes[i] = 0;
    notifyListeners();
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
