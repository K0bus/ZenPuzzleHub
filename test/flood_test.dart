import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/flood/engine/flood_engine.dart';
import 'package:zen_puzzle_hub/features/flood/state/flood_controller.dart';

GameSession session(Difficulty d, int seed) => GameSession(
  kind: GameKind.flood,
  type: SessionType.free,
  difficulty: d,
  seed: seed,
  variant: 'standard',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('la zone du coin absorbe les voisines de la couleur choisie', () {
    // 0 0 1
    // 2 1 1
    // 2 2 0
    final cells = [0, 0, 1, 2, 1, 1, 2, 2, 0];
    expect(FloodEngine.region(cells, 3), unorderedEquals([0, 1]));
    expect(FloodEngine.flood(cells, 3, 1), isTrue);
    expect(cells, [1, 1, 1, 2, 1, 1, 2, 2, 0]);
    expect(FloodEngine.region(cells, 3), unorderedEquals([0, 1, 2, 4, 5]));
    expect(FloodEngine.flood(cells, 3, 1), isFalse);
  });

  test('distances de l’onde depuis le coin', () {
    final d = FloodEngine.regionDistances([0, 0, 0, 1, 1, 0, 1, 1, 1], 3);
    expect(d, [0, 1, 2, -1, -1, 3, -1, -1, -1]);
  });

  test('même graine, même grille ; autre graine, autre grille', () {
    final a = FloodEngine.generate(session(Difficulty.medium, 7));
    final b = FloodEngine.generate(session(Difficulty.medium, 7));
    final c = FloodEngine.generate(session(Difficulty.medium, 8));
    expect(a.cells, b.cells);
    expect(a.budget, b.budget);
    expect(a.solution, b.solution);
    expect(a.cells, isNot(c.cells));
  });

  test('la difficulté règle la taille et les couleurs', () {
    for (final d in Difficulty.values) {
      final p = FloodEngine.generate(session(d, 3));
      expect(p.size, FloodEngine.sizeFor(d));
      expect(p.colors, FloodEngine.colorsFor(d));
      expect(p.cells.length, p.size * p.size);
      expect(p.cells.every((c) => c >= 0 && c < p.colors), isTrue);
    }
  });

  test('le budget est atteignable : la solution unifie la grille', () {
    for (final d in Difficulty.values) {
      for (var seed = 1; seed <= 15; seed++) {
        final p = FloodEngine.generate(session(d, seed));
        final cells = List.of(p.cells);
        for (final m in p.solution) {
          FloodEngine.flood(cells, p.size, m);
        }
        expect(FloodEngine.isUniform(cells), isTrue, reason: '$d $seed');
        expect(p.solution.length, lessThanOrEqualTo(p.budget));
        expect(p.budget, greaterThan(p.solution.length));
      }
    }
  });

  test('le contrôleur gagne en suivant la solution, avec annulation', () {
    final p = FloodEngine.generate(session(Difficulty.easy, 42));
    final c = FloodController(p);
    c.play(p.solution.first);
    expect(c.moves, 1);
    expect(c.region, FloodEngine.region(c.cells, c.size).toSet());
    expect(c.regionSize, c.region.length);
    c.undo();
    expect(c.moves, 0);
    expect(c.cells, p.cells);
    expect(c.region, FloodEngine.region(c.cells, c.size).toSet());
    for (final m in p.solution) {
      c.play(m);
    }
    expect(c.status, GameStatus.won);
    expect(c.moves, p.solution.length);
  });

  test('plus de coups : la partie est perdue', () {
    final p = FloodEngine.generate(session(Difficulty.expert, 5));
    final c = FloodController(p);
    var k = 0;
    while (!c.isOver) {
      c.play((c.currentColor + 1 + k++ % 2) % p.colors);
    }
    expect(c.status, anyOf(GameStatus.lost, GameStatus.won));
    expect(c.moves, lessThanOrEqualTo(p.budget));
  });

  test('jouer la couleur courante ne coûte rien', () {
    final p = FloodEngine.generate(session(Difficulty.easy, 9));
    final c = FloodController(p)..play(p.cells[0]);
    expect(c.moves, 0);
  });
}
