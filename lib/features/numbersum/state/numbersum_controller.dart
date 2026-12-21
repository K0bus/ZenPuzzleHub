import '../../../core/engine/game_controller.dart';
import '../../../core/feedback/feedback_service.dart';
import '../engine/numbersum_engine.dart';

enum CellMark { none, kept, removed }

class NumberSumController extends GameController {
  NumberSumController(this.puzzle)
    : marks = List.filled(puzzle.size * puzzle.size, CellMark.none),
      super(maxLives: 6);

  final NumberSumPuzzle puzzle;
  final List<CellMark> marks;

  /// Vrai : un appui retire la case. Faux : un appui la garde.
  bool eraseMode = true;
  int? errorCell;

  int get size => puzzle.size;

  void toggleMode() {
    eraseMode = !eraseMode;
    notifyListeners();
  }

  List<int> rowCells(int r) => [for (var c = 0; c < size; c++) r * size + c];
  List<int> colCells(int c) => [for (var r = 0; r < size; r++) r * size + c];

  int _sum(List<int> cells, bool Function(CellMark) test) => cells
      .where((i) => test(marks[i]))
      .fold(0, (a, i) => a + puzzle.values[i]);

  /// Somme des cases non retirées d'une ligne.
  int lineSum(List<int> cells) => _sum(cells, (m) => m != CellMark.removed);

  /// La ligne est-elle juste (les cases non retirées font la somme) ?
  bool lineDone(List<int> cells, int target) =>
      _sum(cells, (m) => m != CellMark.removed) == target;

  void tap(int cell, {bool longPress = false}) {
    if (isOver) return;
    final remove = longPress ? !eraseMode : eraseMode;
    final current = marks[cell];
    final wanted = remove ? CellMark.removed : CellMark.kept;
    if (current == wanted) {
      // Un nouvel appui sur une case gardée retire la marque.
      if (current == CellMark.kept) marks[cell] = CellMark.none;
      notifyListeners();
      return;
    }
    if (current == CellMark.removed) return;
    final mustKeep = puzzle.keep[cell];
    if (remove == mustKeep) {
      errorCell = cell;
      Haptics.error();
      loseLife(
        remove
            ? 'Cette case est indispensable : sans elle, impossible '
                  "d'atteindre la somme."
            : 'Cette case est de trop : elle ne peut pas être gardée.',
      );
      notifyListeners();
      return;
    }
    Haptics.tap();
    errorCell = null;
    message = null;
    hint = null;
    marks[cell] = wanted;
    _checkWin();
    notifyListeners();
  }

  void _checkWin() {
    for (var i = 0; i < marks.length; i++) {
      if (!puzzle.keep[i] && marks[i] != CellMark.removed) return;
    }
    win();
  }

  @override
  Hint computeHint() {
    final lines = [
      for (var r = 0; r < size; r++)
        ('ligne', rowCells(r), puzzle.rowTargets[r]),
      for (var c = 0; c < size; c++)
        ('colonne', colCells(c), puzzle.colTargets[c]),
    ];
    for (final (name, cells, target) in lines) {
      final open = cells.where((i) => marks[i] == CellMark.none).toList();
      if (open.isEmpty) continue;
      if (_sum(cells, (m) => m == CellMark.kept) == target) {
        return Hint(
          'Les cases gardées suffisent déjà à atteindre $target dans cette '
          '$name : toutes les autres sont de trop.',
          open,
        );
      }
      if (_sum(cells, (m) => m != CellMark.removed) == target) {
        return Hint(
          'Pour atteindre $target, il faut garder toutes les cases encore '
          'libres de cette $name.',
          open,
        );
      }
    }
    for (var i = 0; i < marks.length; i++) {
      if (marks[i] == CellMark.none && !puzzle.keep[i]) {
        return Hint(
          'Pas de déduction directe. Essaie les combinaisons de cette ligne : '
          'cette case ne fait partie d’aucune.',
          [i],
        );
      }
    }
    return const Hint('Il ne reste que des cases à garder.');
  }
}
