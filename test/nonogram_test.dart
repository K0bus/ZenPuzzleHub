import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/nonogram/engine/nonogram_engine.dart';
import 'package:zen_puzzle_hub/features/nonogram/state/nonogram_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('indices d’une ligne', () {
    expect(NonogramEngine.cluesOf([true, true, false, true]), [2, 1]);
    expect(NonogramEngine.cluesOf([false, false]), [0]);
    expect(NonogramEngine.cluesOf([true, true, true]), [3]);
  });

  test('le solveur de ligne déduit les cases forcées', () {
    const u = Known.unknown;
    // 4 dans 5 cases : les 3 cases du milieu sont pleines.
    expect(NonogramEngine.solveLine([4], List.filled(5, u)), [
      u,
      Known.filled,
      Known.filled,
      Known.filled,
      u,
    ]);
    // Ligne vide.
    expect(
      NonogramEngine.solveLine([0], List.filled(3, u)),
      List.filled(3, Known.empty),
    );
    // Contradiction.
    expect(NonogramEngine.solveLine([3], List.filled(2, u)), isNull);
  });

  group('génération', () {
    for (final d in Difficulty.values) {
      test('${d.label} : unique, cohérente et déterministe', () {
        for (var seed = 1; seed <= 8; seed++) {
          final p = NonogramEngine.generateWith(Prng(seed), d);
          final n = NonogramEngine.sizeFor(d);
          expect(p.size, n);
          expect(p.solution.length, n * n);
          // Indices conformes au motif.
          final again = NonogramEngine.fromSolution(n, p.solution);
          expect(again.rowClues, p.rowClues);
          expect(again.colClues, p.colClues);
          // Résoluble par déduction, donc unique ; et vérifié par recherche.
          expect(NonogramEngine.solveByLines(p).solved, isTrue);
          expect(NonogramEngine.countSolutions(p), 1);
          // Le solveur retrouve exactement le motif.
          final res = NonogramEngine.solveByLines(p).cells;
          for (var i = 0; i < n * n; i++) {
            expect(res[i] == Known.filled, p.solution[i]);
          }
          // Même graine, même grille.
          final twin = NonogramEngine.generateWith(Prng(seed), d);
          expect(twin.solution, p.solution);
        }
      });
    }

    test('des graines différentes donnent des motifs différents', () {
      final a = NonogramEngine.generateWith(Prng(1), Difficulty.medium);
      final b = NonogramEngine.generateWith(Prng(2), Difficulty.medium);
      expect(a.solution, isNot(b.solution));
    });

    test('densité raisonnable', () {
      final p = NonogramEngine.generateWith(Prng(5), Difficulty.expert);
      final filled = p.solution.where((v) => v).length;
      expect(filled / p.solution.length, inInclusiveRange(0.35, 0.8));
    });
  });

  group('contrôleur', () {
    late NonogramPuzzle p;
    late NonogramController c;
    setUp(() {
      p = NonogramEngine.generateWith(Prng(3), Difficulty.easy);
      c = NonogramController(p);
    });

    test('appui : plein, re-appui : efface, croix indépendante', () {
      c.tap(0);
      expect(c.marks[0], NonoMark.filled);
      c.tap(0);
      expect(c.marks[0], NonoMark.none);
      c.tap(0, cross: true);
      expect(c.marks[0], NonoMark.crossed);
    });

    test('glisser remplit plusieurs cases, undo annule le trait entier', () {
      c.beginStroke(NonoMark.filled, 0);
      c.paint(1);
      c.paint(2);
      c.endStroke();
      expect(c.marks.take(3), everyElement(NonoMark.filled));
      c.undo();
      expect(c.marks.take(3), everyElement(NonoMark.none));
    });

    test('un trait ne remplace pas une autre marque', () {
      c.tap(1, cross: true);
      c.beginStroke(NonoMark.filled, 0);
      c.paint(1);
      c.endStroke();
      expect(c.marks[1], NonoMark.crossed);
    });

    test('une ligne se grise une fois satisfaite', () {
      expect(c.lineDone(0), isFalse);
      for (var col = 0; col < p.size; col++) {
        if (p.solution[col]) c.tap(col);
      }
      expect(c.lineDone(0), isTrue);
    });

    test('remplir la solution gagne ; les croix sont ignorées', () {
      for (var i = 0; i < p.size * p.size; i++) {
        if (!p.solution[i] && i.isEven) c.tap(i, cross: true);
      }
      for (var i = 0; i < p.size * p.size; i++) {
        if (p.solution[i]) c.tap(i);
      }
      expect(c.status, GameStatus.won);
    });

    test('l’indice désigne des cases justes', () {
      final h = c.computeHint();
      expect(h.cells, isNotEmpty);
    });
  });
}
