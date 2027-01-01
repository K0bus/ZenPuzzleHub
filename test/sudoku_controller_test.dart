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

  test('le même chiffre faux retapé aussitôt ne coûte qu’une faute', () {
    final p = SudokuEngine.generateWith(Prng(5), 'classic9', Difficulty.easy);
    final c = SudokuController(p);
    final empty = p.givens.indexOf(0);
    final wrong = [
      for (var d = 1; d <= 9; d++)
        if (d != p.solution[empty]) d,
    ];
    c.select(empty);
    c.input(wrong[0]);
    c.input(wrong[0]);
    expect(c.mistakes, 1);
    expect(c.lives, 2);
    expect(c.errorSeq, 2);
    c.input(wrong[1]);
    expect(c.mistakes, 2);
  });

  test('annuler rend le chiffre, ses notes et celles des cases liées', () {
    final p = SudokuEngine.generateWith(Prng(5), 'classic9', Difficulty.easy);
    final c = SudokuController(p);
    final cell = [
      for (var i = 0; i < 81; i++)
        if (p.givens[i] == 0 && c.peers[i].any((j) => p.givens[j] == 0)) i,
    ].first;
    final peer = c.peers[cell].firstWhere((j) => p.givens[j] == 0);
    final digit = p.solution[cell];
    final bit = 1 << (digit - 1);
    c.toggleNotes();
    c.select(cell);
    c.input(digit);
    c.select(peer);
    c.input(digit);
    c.toggleNotes();
    c.select(cell);
    c.input(digit);
    expect(c.notes[cell], 0);
    expect(c.notes[peer], 0);
    c.undo();
    expect(c.values[cell], 0);
    expect(c.notes[cell], bit);
    expect(c.notes[peer], bit);
    expect(c.selected, cell);

    c.erase();
    expect(c.notes[cell], 0);
    c.undo();
    expect(c.notes[cell], bit);
    c.undo();
    c.undo();
    expect(c.canUndo, isFalse);
    expect(c.notes, everyElement(0));
  });

  test('annuler ne rend pas les vies', () {
    final p = SudokuEngine.generateWith(Prng(5), 'classic9', Difficulty.easy);
    final c = SudokuController(p);
    final empty = p.givens.indexOf(0);
    final good = p.solution[empty];
    c.select(empty);
    c.input(good == 1 ? 2 : 1);
    c.input(good);
    c.undo();
    expect(c.lives, 2);
    expect(c.mistakes, 1);
  });

  test('les cases liées suivent les diagonales et les sauts de cavalier', () {
    final x = SudokuController(
      SudokuEngine.generateWith(Prng(3), 'x9', Difficulty.easy),
    );
    expect(x.peers[0], contains(80));
    final k = SudokuController(
      SudokuEngine.generateWith(Prng(3), 'knight9', Difficulty.easy),
    );
    expect(k.peers[2 * 9 + 2], contains(4 * 9 + 3));
  });
}
