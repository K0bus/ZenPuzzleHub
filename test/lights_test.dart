import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/lights/engine/lights_engine.dart';
import 'package:zen_puzzle_hub/features/lights/state/lights_controller.dart';

GameSession _session(Difficulty d, int seed) => GameSession(
  kind: GameKind.lights,
  type: SessionType.free,
  difficulty: d,
  seed: seed,
  variant: 'standard',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('une touche bascule la case et ses voisines', () {
    final lit = List<bool>.filled(25, false);
    final corner = LightsEngine.press(lit, 5, 0);
    expect(
      [
        for (var i = 0; i < 25; i++)
          if (corner[i]) i,
      ],
      [0, 1, 5],
    );
    final middle = LightsEngine.press(lit, 5, 12);
    expect(
      [
        for (var i = 0; i < 25; i++)
          if (middle[i]) i,
      ],
      [7, 11, 12, 13, 17],
    );
  });

  test('presser deux fois la même case annule la touche', () {
    final lit = LightsEngine.press(List<bool>.filled(16, false), 4, 5);
    expect(LightsEngine.press(LightsEngine.press(lit, 4, 9), 4, 9), lit);
  });

  for (final d in Difficulty.values) {
    test('solubilité et minimum (${d.name})', () {
      for (var seed = 0; seed < 8; seed++) {
        final p = LightsEngine.generate(_session(d, seed));
        expect(p.size, LightsEngine.sizeFor(d));
        expect(p.lit.any((l) => l), isTrue);
        final sol = LightsEngine.solve(p.lit, p.size)!;
        expect(sol.length, p.minMoves);
        var s = p.lit;
        for (final c in sol) {
          s = LightsEngine.press(s, p.size, c);
        }
        expect(s.any((l) => l), isFalse);
      }
    });
  }

  test('le minimum est optimal (comparaison à une force brute 4×4)', () {
    final rng = Prng(7);
    for (var t = 0; t < 20; t++) {
      var lit = List<bool>.filled(16, false);
      for (var k = 0; k < 6; k++) {
        lit = LightsEngine.press(lit, 4, rng.nextInt(16));
      }
      var brute = 99;
      for (var mask = 0; mask < 1 << 16; mask++) {
        var s = lit;
        var count = 0;
        for (var c = 0; c < 16; c++) {
          if ((mask >> c) & 1 == 1) {
            s = LightsEngine.press(s, 4, c);
            count++;
          }
        }
        if (count < brute && !s.any((l) => l)) brute = count;
      }
      expect(LightsEngine.solve(lit, 4)!.length, brute);
    }
  });

  test('même graine, même grille', () {
    final a = LightsEngine.generate(_session(Difficulty.hard, 99));
    final b = LightsEngine.generate(_session(Difficulty.hard, 99));
    expect(a.lit, b.lit);
    expect(a.minMoves, b.minMoves);
  });

  test('étoiles', () {
    expect(LightsEngine.starsFor(4, 4), 3);
    expect(LightsEngine.starsFor(7, 4), 2);
    expect(LightsEngine.starsFor(20, 4), 1);
  });

  test('contrôleur : coups, annulation, indice et victoire', () {
    final p = LightsEngine.generate(_session(Difficulty.easy, 3));
    final c = LightsController(p);
    final start = List<bool>.of(c.lit);
    c.tap(0);
    expect(c.moves, 1);
    c.undo();
    expect(c.moves, 0);
    expect(c.lit, start);
    while (!c.isOver) {
      c.showHint();
      c.tap(c.hint!.cells.first);
    }
    expect(c.status, GameStatus.won);
    expect(c.moves, p.minMoves);
    expect(c.stars, 3);
    c.dispose();
  });
}
