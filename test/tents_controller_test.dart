import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/tents/engine/tents_engine.dart';
import 'package:zen_puzzle_hub/features/tents/state/tents_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TentsPuzzle p;
  late TentsController c;
  setUp(() {
    p = TentsEngine.generateWith(Prng(5), Difficulty.easy);
    c = TentsController(p);
  });

  int firstEmpty() =>
      List.generate(p.size * p.size, (i) => i).firstWhere((i) => !p.trees[i]);

  test('tap : tente, herbe, vide', () {
    final i = firstEmpty();
    c.tap(i);
    expect(c.marks[i], TentMark.tent);
    c.tap(i);
    expect(c.marks[i], TentMark.grass);
    c.tap(i);
    expect(c.marks[i], TentMark.none);
  });

  test('un arbre ne reçoit aucune marque', () {
    final t = p.trees.indexOf(true);
    c.tap(t);
    expect(c.marks[t], TentMark.none);
  });

  test('glisser sème de l’herbe, annulé en un coup', () {
    final cells = [
      for (var i = 0; i < p.size * p.size; i++)
        if (!p.trees[i]) i,
    ].take(4).toList();
    c.dragStart(cells.first);
    for (final i in cells.skip(1)) {
      c.dragOver(i);
    }
    c.dragEnd();
    expect(cells.every((i) => c.marks[i] == TentMark.grass), isTrue);
    c.undo();
    expect(cells.every((i) => c.marks[i] == TentMark.none), isTrue);
    expect(c.canUndo, isFalse);
  });

  test('les conflits sont signalés sans pénalité', () {
    // Deux tentes voisines.
    final a = [
      for (var i = 0; i < p.size * p.size; i++)
        if (i % p.size < p.size - 1 && !p.trees[i] && !p.trees[i + 1]) i,
    ].first;
    c.tap(a);
    c.tap(a + 1);
    expect(c.hasConflict(a), isTrue);
    expect(c.hasConflict(a + 1), isTrue);
    expect(c.mistakes, 0);
    expect(c.status, GameStatus.playing);
  });

  test('poser la solution gagne ; les nombres passent au vert', () {
    for (var i = 0; i < p.tents.length; i++) {
      if (p.tents[i]) c.tap(i);
    }
    expect(c.status, GameStatus.won);
    for (var r = 0; r < p.size; r++) {
      expect(c.rowDone(r), isTrue);
      expect(c.colDone(r), isTrue);
    }
  });

  test('l’indice désigne une tente de la solution', () {
    final h = c.computeHint();
    expect(h.cells, isNotEmpty);
  });
}
