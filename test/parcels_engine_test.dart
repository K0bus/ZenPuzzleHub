import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/parcels/engine/parcels_engine.dart';

/// Compte les découpages par force brute (sans le solveur du jeu) : la
/// première case libre reçoit chaque rectangle possible.
int bruteCount(int n, List<int> clues, {int limit = 2}) {
  final used = List.filled(n * n, false);
  final p = ParcelsPuzzle(size: n, clues: clues, solution: const []);
  int fill(int from) {
    var cell = from;
    while (cell < n * n && used[cell]) {
      cell++;
    }
    if (cell == n * n) return 1;
    var found = 0;
    for (var r = cell ~/ n; r < n; r++) {
      for (var c = cell % n; c < n; c++) {
        final q = Parcel.between(cell, r * n + c, n);
        final cells = q.cells(n);
        if (!p.fits(q) || cells.any((i) => used[i])) continue;
        for (final i in cells) {
          used[i] = true;
        }
        found += fill(cell);
        for (final i in cells) {
          used[i] = false;
        }
        if (found >= limit) return limit;
      }
    }
    return found;
  }

  return fill(0);
}

void main() {
  test('rectangles : surface, chevauchement, voisinage', () {
    final a = Parcel.between(7, 0, 5); // (1,2) → (0,0)
    expect(a, const Parcel(0, 0, 1, 2));
    expect(a.area, 6);
    expect(a.cells(5), [0, 1, 2, 5, 6, 7]);
    expect(a.overlaps(const Parcel(1, 2, 3, 3)), isTrue);
    expect(a.overlaps(const Parcel(2, 0, 2, 2)), isFalse);
    expect(a.borders(const Parcel(2, 0, 2, 2)), isTrue);
    expect(a.borders(const Parcel(2, 3, 3, 3)), isFalse); // par le coin
  });

  test('le solveur compte juste sur un jardin ambigu', () {
    // Deux 2 en diagonale dans un carré 2×2 : couchés ou debout.
    const ambiguous = ParcelsPuzzle(
      size: 2,
      clues: [2, 0, 0, 2],
      solution: [Parcel(0, 0, 0, 1), Parcel(1, 0, 1, 1)],
    );
    expect(ParcelsEngine.countSolutions(ambiguous), 2);
    const single = ParcelsPuzzle(
      size: 2,
      clues: [2, 2, 0, 0],
      solution: [Parcel(0, 0, 1, 0), Parcel(0, 1, 1, 1)],
    );
    expect(ParcelsEngine.countSolutions(single), 1);
    const none = ParcelsPuzzle(size: 2, clues: [3, 0, 0, 0], solution: []);
    expect(ParcelsEngine.countSolutions(none), 0);
  });

  test('le solveur s’accorde avec la force brute', () {
    final rng = Prng(5);
    var several = 0;
    for (var k = 0; k < 200; k++) {
      // Nombres d'un vrai jardin, replacés au hasard dans leurs parcelles.
      final p = ParcelsEngine.generateWith(rng, Difficulty.easy);
      final clues = List.filled(25, 0);
      for (final q in p.solution) {
        clues[rng.pick(q.cells(5))] = q.area;
      }
      final count = bruteCount(5, clues);
      if (count > 1) several++;
      expect(
        ParcelsEngine.countSolutions(
          ParcelsPuzzle(size: 5, clues: clues, solution: p.solution),
        ),
        count,
      );
    }
    expect(several, greaterThan(10));
  });

  for (final d in Difficulty.values) {
    test('${d.name} : 40 jardins valides, uniques et sans deviner', () {
      for (var seed = 0; seed < 40; seed++) {
        final p = ParcelsEngine.generateWith(Prng(seed), d);
        final n = ParcelsEngine.sizeFor(d);
        expect(p.size, n);
        final covered = [for (final q in p.solution) ...q.cells(n)]..sort();
        expect(covered, List.generate(n * n, (i) => i));
        expect(p.clues.where((v) => v != 0).length, p.solution.length);
        for (final q in p.solution) {
          expect(q.area, greaterThan(1));
          expect(p.fits(q), isTrue);
        }
        expect(ParcelsEngine.countSolutions(p), 1);
        expect(bruteCount(n, p.clues), 1);
        expect(ParcelsEngine.isLogical(p), isTrue);

        final again = ParcelsEngine.generateWith(Prng(seed), d);
        expect(again.clues, p.clues);
        expect(again.solution, p.solution);
      }
    });
  }
}
