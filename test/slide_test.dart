import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_engine.dart';
import 'package:zen_puzzle_hub/features/slide/state/slide_controller.dart';

GameSession session(Difficulty d, int seed) => GameSession(
  kind: GameKind.slide,
  type: SessionType.free,
  difficulty: d,
  seed: seed,
  variant: 'numbers',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Taquin : génération', () {
    for (final d in Difficulty.values) {
      test('${d.name} : soluble, permutation, pas déjà résolu', () {
        for (var seed = 0; seed < 40; seed++) {
          final p = SlideEngine.generate(session(d, seed));
          expect(p.size, SlideEngine.sizeFor(d));
          expect(List.of(p.tiles)..sort(), [
            for (var i = 0; i < p.size * p.size; i++) i,
          ]);
          expect(SlideEngine.isSolvable(p.tiles, p.size), isTrue);
          expect(SlideEngine.isSolved(p.tiles), isFalse);
        }
      });
    }

    test('même graine, même grille', () {
      final a = SlideEngine.generate(session(Difficulty.hard, 77));
      final b = SlideEngine.generate(session(Difficulty.hard, 77));
      expect(a.tiles, b.tiles);
      final c = SlideEngine.generate(session(Difficulty.hard, 78));
      expect(c.tiles, isNot(a.tiles));
    });

    test('la parité détecte une position impossible', () {
      for (final n in [3, 4, 5]) {
        final t = SlideEngine.solved(n);
        expect(SlideEngine.isSolvable(t, n), isTrue);
        final swapped = List.of(t);
        swapped[0] = t[1];
        swapped[1] = t[0];
        expect(SlideEngine.isSolvable(swapped, n), isFalse);
      }
    });
  });

  group('Taquin : coups', () {
    test('glisser une rangée déplace toutes les tuiles vers le vide', () {
      // 1 2 3 / 4 5 6 / 7 8 _  → toucher le 7 décale 7 et 8.
      final t = SlideEngine.solved(3);
      expect(SlideEngine.slide(t, 3, 6), 8);
      expect(t, [1, 2, 3, 4, 5, 6, 0, 7, 8]);
      // Colonne : toucher le 3 (haut de la colonne 2) fait descendre 3 et 6…
      final u = SlideEngine.solved(3);
      expect(SlideEngine.slide(u, 3, 2), 8);
      expect(u, [1, 2, 0, 4, 5, 3, 7, 8, 6]);
    });

    test('coups illégaux refusés', () {
      final t = SlideEngine.solved(3);
      expect(SlideEngine.slide(t, 3, 0), isNull); // pas aligné
      expect(SlideEngine.slide(t, 3, 8), isNull); // la case vide
      expect(t, SlideEngine.solved(3));
    });
  });

  group('Taquin : contrôleur', () {
    SlideController start() =>
        SlideController(SlideEngine.generate(session(Difficulty.easy, 5)));

    test('compteur, annuler, rejouer', () {
      final c = start();
      final before = List.of(c.tiles);
      final legal = [
        for (var i = 0; i < 9; i++)
          if (c.canSlide(i)) i,
      ];
      expect(legal, isNotEmpty);
      expect(c.move(legal.first), isTrue);
      expect(c.moves, 1);
      expect(c.tiles, isNot(before));
      c.undo();
      expect(c.moves, 0);
      expect(c.tiles, before);
      c.dispose();
    });

    test('victoire en annulant le mélange de bout en bout', () {
      final p = SlideEngine.generate(session(Difficulty.easy, 9));
      final c = SlideController(p);
      // Résolution naïve par recherche en largeur (3×3 : petit).
      final path = _solve(p.tiles, p.size);
      for (final i in path) {
        expect(c.status, GameStatus.playing);
        expect(c.move(i), isTrue);
      }
      expect(c.status, GameStatus.won);
      expect(c.moves, path.length);
      c.dispose();
    });
  });
}

/// Plus court chemin (suite de cases touchées) jusqu'à l'état résolu.
List<int> _solve(List<int> start, int n) {
  final goal = SlideEngine.solved(n).join(',');
  final seen = <String, (String?, int)>{start.join(','): (null, -1)};
  var frontier = [List.of(start)];
  while (frontier.isNotEmpty) {
    final next = <List<int>>[];
    for (final s in frontier) {
      final key = s.join(',');
      if (key == goal) {
        final path = <int>[];
        var k = key;
        while (seen[k]!.$1 != null) {
          path.add(seen[k]!.$2);
          k = seen[k]!.$1!;
        }
        return path.reversed.toList();
      }
      final b = s.indexOf(0);
      for (var i = 0; i < n * n; i++) {
        if (i ~/ n != b ~/ n && i % n != b % n || i == b) continue;
        final t = List.of(s);
        SlideEngine.slide(t, n, i);
        final k = t.join(',');
        if (seen.containsKey(k)) continue;
        seen[k] = (key, i);
        next.add(t);
      }
    }
    frontier = next;
  }
  fail('pas de solution');
}
