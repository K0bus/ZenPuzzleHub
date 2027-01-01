import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_engine.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_solver.dart';
import 'package:zen_puzzle_hub/features/slide/state/slide_controller.dart';

/// Position quelconque (mélange complet, pas seulement quelques coups).
List<int> randomTiles(int seed, int n) {
  final rng = Prng(seed);
  while (true) {
    final tiles = [for (var i = 0; i < n * n; i++) i];
    for (var i = tiles.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final t = tiles[i];
      tiles[i] = tiles[j];
      tiles[j] = t;
    }
    if (SlideEngine.isSolvable(tiles, n) && !SlideEngine.isSolved(tiles)) {
      return tiles;
    }
  }
}

/// Joue le plan et renvoie vrai si la grille finit rangée.
bool plays(List<int> start, int n) {
  final tiles = List.of(start);
  for (final cell in SlideSolver.solve(start, n)!) {
    if (SlideEngine.slide(tiles, n, cell) == null) return false;
  }
  return SlideEngine.isSolved(tiles);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('3×3 : plan optimal, comparé à une recherche en largeur', () {
    // Distances exactes de toutes les positions, depuis l'état résolu.
    final depth = {SlideEngine.solved(3).join(): 0};
    var frontier = [SlideEngine.solved(3)];
    while (frontier.isNotEmpty) {
      final next = <List<int>>[];
      for (final s in frontier) {
        for (final j in SlideEngine.neighbors(s.indexOf(0), 3)) {
          final t = List.of(s);
          SlideEngine.slide(t, 3, j);
          if (depth.containsKey(t.join())) continue;
          depth[t.join()] = depth[s.join()]! + 1;
          next.add(t);
        }
      }
      frontier = next;
    }
    expect(depth, hasLength(181440));
    for (var seed = 0; seed < 150; seed++) {
      final tiles = randomTiles(seed, 3);
      expect(SlideSolver.steps(tiles, 3), hasLength(depth[tiles.join()]!));
      expect(plays(tiles, 3), isTrue);
    }
    // Une des positions les plus éloignées (31 pas).
    const far = [8, 6, 7, 2, 5, 4, 3, 0, 1];
    expect(SlideSolver.steps(far, 3), hasLength(31));
  });

  for (final n in [4, 5]) {
    test('$n×$n : plan valable, déterministe et rapide', () {
      for (var seed = 0; seed < 150; seed++) {
        final tiles = randomTiles(seed, n);
        final clock = Stopwatch()..start();
        final plan = SlideSolver.solve(tiles, n);
        // Très large (quelques ms en vrai) : la machine de CI peut être lente.
        expect(clock.elapsedMilliseconds, lessThan(400));
        expect(SlideSolver.solve(tiles, n), plan);
        expect(plays(tiles, n), isTrue, reason: 'graine $seed');
      }
    });
  }

  test('position impossible ou déjà rangée', () {
    for (final n in [3, 4, 5]) {
      final t = SlideEngine.solved(n);
      expect(SlideSolver.solve(t, n), isEmpty);
      t[0] = 2;
      t[1] = 1;
      expect(SlideSolver.solve(t, n), isNull);
    }
  });

  group('indices', () {
    /// Suit les indices jusqu'au bout, sans jamais repasser par une position.
    void follow(SlideController c) {
      final seen = <String>{c.tiles.join(',')};
      while (c.status == GameStatus.playing) {
        c.showHint();
        final cells = c.hint!.cells;
        expect(cells, hasLength(1));
        expect(c.hint!.message, contains('tuile ${c.tiles[cells.single]}'));
        expect(c.canSlide(cells.single), isTrue);
        expect(c.move(cells.single), isTrue);
        expect(seen.add(c.tiles.join(',')), isTrue, reason: 'cycle');
      }
      expect(c.status, GameStatus.won);
    }

    for (final d in Difficulty.values) {
      test('${d.name} : les suivre termine toujours la grille', () {
        for (var seed = 0; seed < 60; seed++) {
          final c = SlideController(SlideEngine.generateWith(Prng(seed), d));
          follow(c);
          c.dispose();
        }
      });
    }

    test('après un écart ou une annulation, le plan est refait', () {
      for (var seed = 0; seed < 40; seed++) {
        final rng = Prng(seed);
        final c = SlideController(
          SlideEngine.generateWith(Prng(seed), Difficulty.hard),
        );
        for (var k = 0; k < 25; k++) {
          c.showHint();
          if (rng.nextInt(3) == 0) {
            c.undo();
          } else if (rng.nextInt(2) == 0) {
            c.move(rng.pick(SlideEngine.neighbors(c.blank, c.size)));
          } else {
            c.move(c.hint!.cells.single);
          }
        }
        follow(c);
        c.dispose();
      }
    });
  });
}
