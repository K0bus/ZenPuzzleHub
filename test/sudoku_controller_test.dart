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
}
