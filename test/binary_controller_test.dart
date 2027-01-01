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

  /// Grille 6 × 6 sans indice ni signe, pour provoquer les conflits voulus.
  BinaryController blank() {
    final n = p.size;
    return BinaryController(
      BinaryPuzzle(
        size: n,
        solution: p.solution,
        givens: List.filled(n * n, 0),
        hSigns: List.filled(n * (n - 1), 0),
        vSigns: List.filled(n * (n - 1), 0),
      ),
    );
  }

  test('passer par « soleil » pour poser une lune n’est pas une faute', () {
    final b = blank();
    b.tap(0);
    b.tap(1);
    b.tap(2); // trois soleils à la suite : signalé, pas encore compté
    expect(b.conflicts, contains(2));
    expect(b.message, isNotNull);
    expect(b.mistakes, 0);
    b.tap(2); // lune
    expect(b.conflicts, isEmpty);
    b.tap(b.size * 2);
    expect(b.mistakes, 0);
  });

  test('une case laissée en conflit compte une seule faute', () {
    final b = blank();
    b.tap(0);
    b.tap(1);
    b.tap(2);
    b.tap(b.size * 2);
    expect(b.mistakes, 1);
    b.tap(b.size * 2 + 3);
    expect(b.mistakes, 1);
  });

  test('demander un indice stabilise la case en cours', () {
    final b = blank();
    b.tap(0);
    b.tap(1);
    b.tap(2);
    b.showHint();
    expect(b.mistakes, 1);
    b.showHint();
    expect(b.mistakes, 1);
  });

  test('annuler défait les appuis d’une même case en un coup', () {
    final b = blank();
    b.tap(0);
    b.tap(5);
    b.tap(5);
    expect(b.cells[5], moon);
    b.undo();
    expect(b.cells[5], 0);
    expect(b.cells[0], sun);
    b.undo();
    expect(b.cells[0], 0);
    expect(b.canUndo, isFalse);
  });

  test('un tour complet ne laisse rien à annuler', () {
    final b = blank();
    b.tap(0);
    b.tap(0);
    b.tap(0);
    expect(b.canUndo, isFalse);
  });

  test('annuler une faute en attente ne la compte pas', () {
    final b = blank();
    b.tap(0);
    b.tap(1);
    b.tap(2);
    b.undo();
    b.tap(b.size * 2);
    expect(b.mistakes, 0);
  });

  test('gagner sans erreur, même en passant par des soleils fautifs', () {
    for (var i = 0; i < c.cells.length; i++) {
      while (c.cells[i] != p.solution[i]) {
        c.tap(i);
      }
    }
    expect(c.status, GameStatus.won);
    expect(c.perfect, isTrue);
  });

  test('l’indice montre toujours une case, en conflit si possible', () {
    final b = blank();
    final n = b.size;
    // Une case fausse sans conflit, avant trois symboles identiques.
    final free = n * n - 1;
    void set(int i, int v) {
      while (b.cells[i] != v) {
        b.tap(i);
      }
    }

    set(0, 3 - p.solution[0]);
    expect(b.conflicts, isEmpty);
    expect(b.computeHint().cells, [0]);
    expect(b.computeHint().message, contains('aucune règle'));
    for (final i in [free - 2, free - 1, free]) {
      set(i, sun);
    }
    final hint = b.computeHint();
    expect(b.conflicts, contains(hint.cells.single));
    expect(b.cells[hint.cells.single], isNot(p.solution[hint.cells.single]));
    expect(hint.message, contains('enfreint'));
  });
}
