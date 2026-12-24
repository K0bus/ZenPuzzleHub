import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/hashi/engine/hashi_engine.dart';

void main() {
  for (final d in Difficulty.values) {
    test('${d.name} : solution valide, connexe et unique', () {
      for (var seed = 0; seed < 8; seed++) {
        final p = HashiEngine.generateWith(Prng(mixSeed(seed)), d);
        expect(p.solution.every((c) => c >= 0 && c <= 2), isTrue);
        expect(HashiEngine.noCrossing(p, p.solution), isTrue);
        expect(HashiEngine.connected(p, p.solution), isTrue);
        expect(HashiEngine.isSolved(p, p.solution), isTrue);
        expect(HashiEngine.countSolutions(p), 1, reason: 'seed $seed');
        // Les îles tiennent dans la grille, sans doublon ni voisines collées.
        final seen = <int>{};
        for (final i in p.islands) {
          expect(i.x, inInclusiveRange(0, p.width - 1));
          expect(i.y, inInclusiveRange(0, p.height - 1));
          expect(seen.add(i.y * p.width + i.x), isTrue);
          expect(i.n, inInclusiveRange(1, 8));
        }
      }
    });
  }

  test('même graine, même grille', () {
    final a = HashiEngine.generateWith(Prng(42), Difficulty.medium);
    final b = HashiEngine.generateWith(Prng(42), Difficulty.medium);
    expect(a.solution, b.solution);
    expect(
      [for (final i in a.islands) '${i.x},${i.y},${i.n}'],
      [for (final i in b.islands) '${i.x},${i.y},${i.n}'],
    );
  });

  test('des graines différentes donnent des grilles différentes', () {
    final a = HashiEngine.generateWith(Prng(1), Difficulty.medium);
    final b = HashiEngine.generateWith(Prng(2), Difficulty.medium);
    expect([
      for (final i in a.islands) '${i.x},${i.y}',
    ], isNot([for (final i in b.islands) '${i.x},${i.y}']));
  });

  test('un réseau en deux morceaux n’est pas résolu', () {
    final p = HashiEngine.generateWith(Prng(7), Difficulty.medium);
    // On retire une arête-pont : soit le degré, soit la connexité casse.
    final broken = List.of(p.solution);
    final e = broken.indexWhere((c) => c > 0);
    broken[e] = 0;
    expect(HashiEngine.isSolved(p, broken), isFalse);
  });

  test('deux ponts qui se croisent sont détectés', () {
    final p = HashiEngine.generateWith(Prng(11), Difficulty.hard);
    for (var e = 0; e < p.edges.length; e++) {
      if (p.crossings[e].isEmpty) continue;
      final counts = List.filled(p.edges.length, 0);
      counts[e] = 1;
      counts[p.crossings[e].first] = 1;
      expect(HashiEngine.noCrossing(p, counts), isFalse);
      return;
    }
  });

  test('la connexité est exigée : deux amas valides séparés', () {
    // Deux paires d'îles : 1-1 et 1-1, sans lien entre elles.
    final islands = [
      const HashiIsland(0, 0, 1),
      const HashiIsland(2, 0, 1),
      const HashiIsland(0, 4, 1),
      const HashiIsland(2, 4, 1),
    ];
    final edges = HashiEngine.candidateEdges(islands);
    final p = HashiPuzzle(
      width: 5,
      height: 5,
      islands: islands,
      edges: edges,
      solution: List.filled(edges.length, 0),
    );
    final counts = [for (final e in edges) e.horizontal ? 1 : 0];
    expect(HashiEngine.degrees(p, counts), everyElement(1));
    expect(HashiEngine.connected(p, counts), isFalse);
    expect(HashiEngine.isSolved(p, counts), isFalse);
    expect(HashiEngine.countSolutions(p), 0);
  });
}
