import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/numbersum/engine/numbersum_engine.dart';
import 'package:zen_puzzle_hub/features/numbersum/state/numbersum_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NumberSumPuzzle p;
  late NumberSumController c;
  setUp(() {
    p = NumberSumEngine.generateWith(Prng(3), Difficulty.easy);
    c = NumberSumController(p);
  });

  /// Retire les cases superflues de la ligne [r] (solution connue).
  void solveRow(int r) {
    for (final i in c.rowCells(r)) {
      if (!p.keep[i]) c.tap(i);
    }
  }

  test('la somme courante suit les cases retirées', () {
    final cells = c.rowCells(0);
    final full = cells.fold(0, (a, i) => a + p.values[i]);
    expect(c.lineSum(cells), full);
    final extra = cells.firstWhere((i) => !p.keep[i]);
    c.tap(extra);
    expect(c.lineSum(cells), full - p.values[extra]);
  });

  test('verrouiller une ligne dont la somme n’est pas atteinte est refusé', () {
    c.toggleLock(c.rowLine(0));
    expect(c.isLineLocked(0), isFalse);
    expect(c.message, isNotNull);
  });

  test('ligne juste : un appui sur la cible verrouille, un autre libère', () {
    solveRow(0);
    expect(c.lineSum(c.rowCells(0)), p.rowTargets[0]);
    c.toggleLock(c.rowLine(0));
    expect(c.isLineLocked(0), isTrue);
    for (final i in c.rowCells(0)) {
      expect(c.isCellLocked(i), isTrue);
    }
    c.toggleLock(c.rowLine(0));
    expect(c.isLineLocked(0), isFalse);
    expect(c.isCellLocked(c.rowCells(0).first), isFalse);
  });

  test('les cases d’une ligne verrouillée ne sont plus modifiables', () {
    solveRow(0);
    c.toggleLock(c.rowLine(0));
    final kept = c.rowCells(0).firstWhere((i) => p.keep[i]);
    final lives = c.lives;
    c.tap(kept); // retirer une case indispensable coûterait une vie
    c.tap(kept, longPress: true);
    expect(c.marks[kept], CellMark.none);
    expect(c.lives, lives);
    expect(c.errorCell, isNull);
  });

  test('une colonne se verrouille aussi, et fige ses cases', () {
    for (final i in c.colCells(1)) {
      if (!p.keep[i]) c.tap(i);
    }
    c.toggleLock(c.colLine(1));
    expect(c.isLineLocked(c.colLine(1)), isTrue);
    expect(c.isCellLocked(c.colCells(1).first), isTrue);
    expect(c.isCellLocked(c.colCells(2).first), isFalse);
  });
}
