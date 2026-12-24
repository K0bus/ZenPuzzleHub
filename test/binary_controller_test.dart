import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/binary/engine/binary_engine.dart';
import 'package:zen_puzzle_hub/features/binary/state/binary_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BinaryPuzzle p;
  late BinaryController c;
  setUp(() {
    p = BinaryEngine.generateWith(Prng(5), Difficulty.easy);
    c = BinaryController(p);
  });

  int firstEmpty() => c.cells.indexOf(0);

  test('un appui alterne vide, soleil, lune, vide', () {
    final i = firstEmpty();
    c.tap(i);
    expect(c.cells[i], sun);
    c.tap(i);
    expect(c.cells[i], moon);
    c.tap(i);
    expect(c.cells[i], 0);
  });

  test('les cases de départ sont verrouillées', () {
    final g = p.givens.indexWhere((v) => v != 0);
    final before = c.cells[g];
    c.tap(g);
    expect(c.cells[g], before);
  });

  test('annuler restaure la case', () {
    final i = firstEmpty();
    c.tap(i);
    c.undo();
    expect(c.cells[i], 0);
    expect(c.canUndo, isFalse);
  });

  test('remplir avec la solution gagne', () {
    for (var i = 0; i < c.cells.length; i++) {
      while (c.cells[i] != p.solution[i]) {
        c.tap(i);
      }
    }
    expect(c.status, GameStatus.won);
  });

  test('une case contraire à la solution est signalée par l’indice', () {
    final i = firstEmpty();
    c.tap(i);
    if (c.cells[i] == p.solution[i]) c.tap(i);
    expect(c.computeHint().cells, [i]);
  });
}
