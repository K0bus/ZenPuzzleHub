import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/features/pipes/engine/pipes_engine.dart';
import 'package:zen_puzzle_hub/features/pipes/state/pipes_controller.dart';
import 'package:zen_puzzle_hub/features/pipes/ui/pipes_painter.dart';

/// 2 × 2, source et arrivée sur la ligne du haut. La route passe par le bas :
/// 0 ↓ 2 → 3 ↑ 1. Tout est tourné d'un quart de tour au départ.
PipesPuzzle _puzzle({
  List<int> solved = const [
    Dir.w | Dir.s,
    Dir.s | Dir.e,
    Dir.n | Dir.e,
    Dir.n | Dir.w,
  ],
  List<int> turns = const [1, 1, 1, 1],
  List<int> route = const [0, 2, 3, 1],
  List<int> checkpoints = const [],
  int? maxMoves,
}) => PipesPuzzle(
  size: 2,
  solved: solved,
  turns: turns,
  sourceRow: 0,
  sinkRow: 0,
  route: route,
  checkpoints: checkpoints,
  maxMoves: maxMoves,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('trois quarts de tour par tuile relient la source à l’arrivée', () {
    final c = PipesController(_puzzle());
    for (var i = 0; i < 4; i++) {
      for (var k = 0; k < 3; k++) {
        expect(c.status, GameStatus.playing);
        c.rotate(i);
      }
    }
    expect(c.status, GameStatus.won);
    expect(c.moves, 12);
  });

  test('une croix ne consomme pas de coup', () {
    final c = PipesController(
      _puzzle(solved: const [15, 12, 3, 9], maxMoves: 5),
    );
    var changes = 0;
    c
      ..addListener(() => changes++)
      ..rotate(0);
    expect(c.moves, 0);
    expect(c.movesLeft, 5);
    expect(c.canUndo, isFalse);
    expect(changes, 0);
  });

  test('annuler remet la tuile, rend le coup et recalcule l’eau', () {
    final c = PipesController(_puzzle(maxMoves: 20));
    final start = List.of(c.masks), dry = Set.of(c.wet);
    for (var k = 0; k < 3; k++) {
      c.rotate(0);
    }
    c.rotate(2);
    expect(c.wet, contains(0));
    expect(c.taps, [3, 0, 1, 0]);
    expect(c.movesLeft, 16);
    while (c.canUndo) {
      c.undo();
    }
    expect(c.masks, start);
    expect(c.taps, [0, 0, 0, 0]);
    expect(c.movesLeft, 20);
    expect(c.wet, dry);
  });

  test('plus de coups : la partie est perdue et ne s’annule plus', () {
    final c = PipesController(_puzzle(maxMoves: 2))
      ..rotate(0)
      ..rotate(1);
    expect(c.status, GameStatus.lost);
    expect(c.canUndo, isFalse);
  });

  test('arrivée atteinte sans l’étape : le budget de coups reste compté', () {
    // Ligne droite en haut (0 → 1), étape obligatoire en bas.
    PipesController at(int? max) => PipesController(
      _puzzle(
        solved: const [Dir.w | Dir.e, Dir.e | Dir.w, 3, 9],
        turns: const [1, 1, 0, 0],
        checkpoints: const [2],
        maxMoves: max,
      ),
    );
    final free = at(null)
      ..rotate(0)
      ..rotate(1);
    expect(free.status, GameStatus.playing);
    expect(free.message, contains('étape'));
    final tight = at(2)
      ..rotate(0)
      ..rotate(1);
    expect(tight.status, GameStatus.lost);
  });

  test('libellé d’une tuile pour le lecteur d’écran', () {
    final c = PipesController(
      _puzzle(turns: const [0, 1, 1, 1], checkpoints: const [0]),
    );
    expect(
      PipesBoardPainter.label(c, 0),
      'Ligne 1, colonne 1, ouvert bas, gauche, source à gauche, '
      'étape obligatoire, en eau',
    );
  });
}
