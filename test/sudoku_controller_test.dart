import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_engine.dart';
import 'package:zen_puzzle_hub/features/sudoku/state/sudoku_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('chiffre actif et compteur de restants', () {
    final p = SudokuEngine.generateWith(Prng(3), 'classic9', Difficulty.easy);
    final c = SudokuController(p);
    final given = p.givens.indexWhere((v) => v != 0);
    c.select(given);
    expect(c.activeDigit, p.givens[given]);

    final empty = p.givens.indexOf(0);
    final digit = p.solution[empty];
    final before = c.remaining(digit);
    c.select(empty);
    c.input(digit);
    expect(c.values[empty], digit);
    expect(c.activeDigit, digit);
    expect(c.remaining(digit), before - 1);

    // Sur une case remplie, le pavé ne fait que changer le chiffre surligné.
    c.input(digit == 1 ? 2 : 1);
    expect(c.values[empty], digit);
    expect(c.activeDigit, digit == 1 ? 2 : 1);
  });

  test('pose et erreur incrémentent les compteurs d\'animation', () {
    final p = SudokuEngine.generateWith(Prng(5), 'classic9', Difficulty.easy);
    final c = SudokuController(p);
    final empty = p.givens.indexOf(0);
    final good = p.solution[empty];
    final bad = good == 1 ? 2 : 1;
    c.select(empty);
    c.input(bad);
    expect(c.errorSeq, 1);
    expect(c.errorDigit, bad);
    expect(c.placeSeq, 0);
    c.input(good);
    expect(c.placeSeq, 1);
    expect(c.lastPlaced, empty);
    expect(c.errorDigit, isNull);
  });
}
