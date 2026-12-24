import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/colorsort/engine/colorsort_engine.dart';

List<List<int>> copy(List<List<int>> t) => [for (final x in t) List.of(x)];

void main() {
  group('génération', () {
    for (final d in Difficulty.values) {
      test('${d.label} : soluble, bien formé et déterministe', () {
        for (var seed = 1; seed <= 25; seed++) {
          final p = ColorSortEngine.generateWith(Prng(seed), d);
          final q = ColorSortEngine.generateWith(Prng(seed), d);
          expect(p.tubes, q.tubes);
          expect(p.colors, ColorSortEngine.colorsFor(d));
          expect(
            p.tubes.where((t) => t.isEmpty).length,
            ColorSortEngine.emptyFor(d),
          );
          final count = List.filled(p.colors, 0);
          for (final t in p.tubes) {
            expect(t.length <= p.capacity, isTrue);
            for (final c in t) {
              count[c]++;
            }
          }
          expect(count.every((n) => n == p.capacity), isTrue);
          expect(ColorSortEngine.isSolved(p.tubes, p.capacity), isFalse);
          // La solution trouvée se rejoue jusqu'à la victoire.
          final sol = ColorSortEngine.solve(
            p.tubes,
            p.capacity,
            maxNodes: 200000,
          );
          expect(sol, isNotNull, reason: 'seed $seed');
          final t = copy(p.tubes);
          for (final m in sol!) {
            expect(
              ColorSortEngine.pour(t, p.capacity, m.from, m.to),
              isNotNull,
            );
          }
          expect(ColorSortEngine.isSolved(t, p.capacity), isTrue);
        }
      });
    }

    test('la marche à rebours est toujours soluble', () {
      for (final d in Difficulty.values) {
        for (var seed = 1; seed <= 10; seed++) {
          final tubes = ColorSortEngine.scrambleForTest(
            Prng(seed),
            ColorSortEngine.colorsFor(d),
            ColorSortEngine.capacityFor(d),
            ColorSortEngine.emptyFor(d),
          );
          expect(
            ColorSortEngine.isSolved(tubes, ColorSortEngine.capacityFor(d)),
            isFalse,
          );
          expect(
            ColorSortEngine.solve(
              tubes,
              ColorSortEngine.capacityFor(d),
              maxNodes: 300000,
            ),
            isNotNull,
          );
        }
      }
    });
  });

  group('règles de versement', () {
    test('verse la couche supérieure et les couches identiques contiguës', () {
      final t = [
        [0, 1, 1],
        <int>[],
        [2, 1],
      ];
      final p = ColorSortEngine.pour(t, 4, 0, 1)!;
      expect(p.count, 2);
      expect(t[0], [0]);
      expect(t[1], [1, 1]);
      expect(ColorSortEngine.pour(t, 4, 2, 1)!.count, 1);
      expect(t[1], [1, 1, 1]);
    });

    test('refuse une couleur différente, une source vide, un tube plein', () {
      final t = [
        [0, 1],
        [1, 0],
        <int>[],
        [2, 2, 2, 2],
      ];
      expect(ColorSortEngine.pourable(t, 4, 0, 1), 0);
      expect(ColorSortEngine.pourable(t, 4, 2, 0), 0);
      expect(ColorSortEngine.pourable(t, 4, 0, 3), 0);
      expect(ColorSortEngine.pourable(t, 4, 0, 0), 0);
    });

    test('ne verse que ce qui tient dans la destination', () {
      final t = [
        [0, 0, 0],
        [1, 0, 0],
      ];
      final p = ColorSortEngine.pour(t, 4, 0, 1)!;
      expect(p.count, 1);
      expect(t[0], [0, 0]);
      expect(t[1], [1, 0, 0, 0]);
    });

    test('annuler un versement rend l\'état initial', () {
      final p = ColorSortEngine.generateWith(Prng(3), Difficulty.medium);
      final t = copy(p.tubes);
      final moves = <Pour>[];
      final rng = Prng(9);
      for (var i = 0; i < 40; i++) {
        final m = ColorSortEngine.pour(
          t,
          p.capacity,
          rng.nextInt(t.length),
          rng.nextInt(t.length),
        );
        if (m != null) moves.add(m);
      }
      expect(moves, isNotEmpty);
      for (final m in moves.reversed) {
        ColorSortEngine.undo(t, m);
      }
      expect(t, p.tubes);
    });

    test('victoire : tubes vides ou pleins d\'une seule couleur', () {
      expect(
        ColorSortEngine.isSolved([
          [0, 0],
          <int>[],
          [1, 1],
        ], 2),
        isTrue,
      );
      expect(
        ColorSortEngine.isSolved([
          [0, 0],
          [1],
          [1],
        ], 2),
        isFalse,
      );
    });
  });
}
