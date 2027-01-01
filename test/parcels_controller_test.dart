import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/features/parcels/engine/parcels_engine.dart';
import 'package:zen_puzzle_hub/features/parcels/state/parcels_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 3 . .      A A A
  // 4 . 2  →   B B C
  // . . .      B B C
  const a = Parcel(0, 0, 0, 2);
  const b = Parcel(1, 0, 2, 1);
  const c = Parcel(1, 2, 2, 2);
  const puzzle = ParcelsPuzzle(
    size: 3,
    clues: [3, 0, 0, 4, 0, 2, 0, 0, 0],
    solution: [a, b, c],
  );

  void draw(ParcelsController g, int from, int to) => g
    ..dragStart(from)
    ..dragOver(to)
    ..dragEnd();

  test('le jardin d’essai a une seule solution', () {
    expect(ParcelsEngine.countSolutions(puzzle), 1);
  });

  test('tracer depuis n’importe quel coin, puis gagner', () {
    final g = ParcelsController(puzzle);
    draw(g, 2, 0);
    draw(g, 7, 3);
    expect(g.placed, [a, b]);
    expect(g.fitting, 2);
    expect(g.status, GameStatus.playing);
    g.dragStart(5);
    g.dragOver(8);
    expect(g.draft, c);
    expect(g.status, GameStatus.playing);
    g.dragEnd();
    expect(g.status, GameStatus.won);
    expect(g.lives, isNull);
    g.tap(0);
    g.undo();
    expect(g.placed.length, 3);
  });

  test('un tracé remplace les parcelles qu’il chevauche', () {
    final g = ParcelsController(puzzle);
    draw(g, 0, 1);
    draw(g, 3, 4);
    draw(g, 0, 3);
    expect(g.placed, [const Parcel(0, 0, 1, 0)]);
    g.undo();
    expect(
      g.placed,
      unorderedEquals(const [Parcel(0, 0, 0, 1), Parcel(1, 0, 1, 1)]),
    );
    g.undo();
    g.undo();
    expect(g.placed, isEmpty);
    expect(g.canUndo, isFalse);
  });

  test('un tracé d’une case ou abandonné ne pose rien', () {
    final g = ParcelsController(puzzle)
      ..dragStart(4)
      ..dragEnd()
      ..dragStart(0)
      ..dragOver(2)
      ..dragCancel();
    expect(g.placed, isEmpty);
    expect(g.canUndo, isFalse);
    expect(g.draft, isNull);
  });

  test('reposer la même parcelle ne compte pas comme un coup', () {
    final g = ParcelsController(puzzle);
    draw(g, 0, 2);
    draw(g, 2, 0);
    expect(g.placed, [a]);
    g.undo();
    expect(g.canUndo, isFalse);
  });

  test('toucher enlève ; deux touches posent une parcelle', () {
    final g = ParcelsController(puzzle)
      ..tap(0)
      ..tap(2);
    expect(g.placed, [a]);
    expect(g.corner, isNull);
    g.tap(1);
    expect(g.placed, isEmpty);
    g
      ..tap(4)
      ..tap(4);
    expect(g.corner, isNull);
    expect(g.placed, isEmpty);
    g.undo();
    expect(g.placed, [a]);
  });

  test('indice : d’abord la parcelle fausse, puis une parcelle sûre', () {
    final g = ParcelsController(puzzle);
    draw(g, 3, 5); // couvre le 4 et le 2
    draw(g, 0, 2);
    var h = g.computeHint();
    expect(h.cells, [3, 4, 5]);
    expect(h.message, contains('plusieurs nombres'));
    g.tap(3);
    draw(g, 3, 4); // un seul nombre, mauvaise surface
    expect(g.computeHint().message, contains('surface'));
    g.tap(3);
    draw(g, 7, 8);
    expect(g.computeHint().message, contains('aucun nombre'));
    g.tap(7);
    // Un indice de pose est toujours une parcelle de la solution.
    h = g.computeHint();
    while (true) {
      final p = Parcel.between(h.cells.first, h.cells.last, 3);
      expect(puzzle.solution, contains(p));
      expect(g.placed, isNot(contains(p)));
      draw(g, h.cells.first, h.cells.last);
      if (g.isOver) break;
      h = g.computeHint();
    }
    expect(g.status, GameStatus.won);
  });

  test('une parcelle de bonne taille mais mal placée est signalée', () {
    const wide = ParcelsPuzzle(
      size: 3,
      clues: [0, 3, 0, 3, 0, 0, 3, 0, 0],
      solution: [Parcel(0, 0, 0, 2), Parcel(1, 0, 1, 2), Parcel(2, 0, 2, 2)],
    );
    expect(ParcelsEngine.countSolutions(wide), 1);
    final g = ParcelsController(wide);
    draw(g, 1, 7);
    expect(g.fitting, 1);
    expect(g.computeHint().message, contains('autrement'));
  });
}
