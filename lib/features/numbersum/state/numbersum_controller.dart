import 'dart:async';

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
  Timer? _errorTimer;

  /// Lignes verrouillées : lignes `0..n-1`, colonnes `n..2n-1`.
  final Set<int> lockedLines = {};

  int get size => puzzle.size;

  @override
  int get fingerprint => gridHash([
    size,
    ...puzzle.values,
    for (final k in puzzle.keep) k ? 1 : 0,
  ]);

  @override
  Map<String, dynamic> saveState() => {
    'marks': [for (final m in marks) m.index],
    'locked': lockedLines.toList()..sort(),
    'erase': eraseMode,
  };

  @override
  void restoreState(Map<String, dynamic> json) {
    final savedMarks = [
      for (final m in List<int>.from(json['marks'] as List)) CellMark.values[m],
    ];
    final locked = List<int>.from(json['locked'] as List);
    final erase = json['erase'] as bool;
    if (savedMarks.length != marks.length ||
        locked.any((l) => l < 0 || l >= 2 * size)) {
      throw const FormatException('sommes : taille');
    }
    // Seules les marques justes sont posées ; une ligne verrouillée n'a plus
    // rien à retirer.
    var left = false;
    for (var i = 0; i < savedMarks.length; i++) {
      final wrong = puzzle.keep[i] ? CellMark.removed : CellMark.kept;
      if (savedMarks[i] == wrong) {
        throw const FormatException('sommes : marque');
      }
      if (puzzle.keep[i] || savedMarks[i] == CellMark.removed) continue;
      left = true;
      if (locked.contains(i ~/ size) || locked.contains(size + i % size)) {
        throw const FormatException('sommes : verrou');
      }
    }
    if (!left) throw const FormatException('sommes : partie finie');
    marks.setAll(0, savedMarks);
    lockedLines
      ..clear()
      ..addAll(locked);
    eraseMode = erase;
  }

  void toggleMode() {
    eraseMode = !eraseMode;
    notifyListeners();
  }

  /// Identifiant de la ligne [r] pour le verrouillage.
  int rowLine(int r) => r;

  /// Identifiant de la colonne [c] pour le verrouillage.
  int colLine(int c) => size + c;

  List<int> lineCells(int line) =>
      line < size ? rowCells(line) : colCells(line - size);

  int lineTarget(int line) =>
      line < size ? puzzle.rowTargets[line] : puzzle.colTargets[line - size];

  bool isLineLocked(int line) => lockedLines.contains(line);

  /// Une case est figée dès que sa ligne ou sa colonne est verrouillée.
  bool isCellLocked(int cell) =>
      lockedLines.contains(cell ~/ size) ||
      lockedLines.contains(size + cell % size);

  /// Appui sur le chiffre cible d'une ligne : verrouille si la somme est
  /// atteinte, déverrouille si elle l'était déjà.
  void toggleLock(int line) {
    if (isOver) return;
    if (lockedLines.remove(line)) {
      Haptics.tick();
      notifyListeners();
      return;
    }
    final cells = lineCells(line);
    if (lineSum(cells) != lineTarget(line)) {
      Haptics.tick();
      say('La somme n’est pas encore atteinte : rien à verrouiller.');
      notifyListeners();
      return;
    }
    lockedLines.add(line);
    message = null;
    Haptics.success();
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
    if (isCellLocked(cell)) {
      Haptics.tick();
      say('Cette ligne est verrouillée : touche sa cible pour la libérer.');
      notifyListeners();
      return;
    }
    final remove = longPress ? !eraseMode : eraseMode;
    final current = marks[cell];
    final wanted = remove ? CellMark.removed : CellMark.kept;
    if (current == wanted) {
      // Un nouvel appui sur une case gardée retire la marque.
      if (current == CellMark.kept) {
        marks[cell] = CellMark.none;
        Haptics.tap();
      }
      notifyListeners();
      return;
    }
    if (current == CellMark.removed) return;
    if (current == CellMark.kept) {
      // Une case gardée est forcément juste : la toucher par mégarde ne coûte
      // rien (un appui long retire la marque).
      Haptics.tick();
      return;
    }
    final mustKeep = puzzle.keep[cell];
    if (remove == mustKeep) {
      errorCell = cell;
      _errorTimer?.cancel();
      _errorTimer = Timer(const Duration(milliseconds: 700), () {
        if (errorCell != cell) return;
        errorCell = null;
        notifyListeners();
      });
      loseLife(
        remove
            ? 'Cette case est indispensable : sans elle, impossible '
                  "d'atteindre la somme."
            : 'Cette case est de trop : elle ne peut pas être gardée.',
      );
      // La fin de partie a sa propre vibration (GameScaffold).
      if (!isOver) Haptics.error();
      notifyListeners();
      return;
    }
    _errorTimer?.cancel();
    errorCell = null;
    message = null;
    hint = null;
    marks[cell] = wanted;
    _checkWin();
    if (!isOver) Haptics.tap();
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

  @override
  void dispose() {
    _errorTimer?.cancel();
    super.dispose();
  }
}
