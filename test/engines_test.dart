import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/arrows/engine/arrows_engine.dart';
import 'package:zen_puzzle_hub/features/kings/engine/kings_engine.dart';
import 'package:zen_puzzle_hub/features/mahjong/engine/mahjong_engine.dart';
import 'package:zen_puzzle_hub/features/numbersum/engine/numbersum_engine.dart';
import 'package:zen_puzzle_hub/features/pipes/engine/pipes_engine.dart';
import 'package:zen_puzzle_hub/features/snap/engine/snap_engine.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_engine.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_rules.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_solver.dart';

GameSession session(
  GameKind kind,
  Difficulty d,
  int seed, [
  String variant = 'standard',
]) => GameSession(
  kind: kind,
  type: SessionType.free,
  difficulty: d,
  seed: seed,
  variant: variant,
);

void main() {
  test('Prng est déterministe', () {
    final a = Prng(42), b = Prng(42);
    expect(
      List.generate(20, (_) => a.nextInt(1000)),
      List.generate(20, (_) => b.nextInt(1000)),
    );
  });

  test('le défi du jour est le même pour tous', () {
    final date = DateTime(2026, 12, 12);
    for (final kind in GameKind.values) {
      final s1 = GameSession.daily(kind, date);
      final s2 = GameSession.daily(kind, date);
      expect(s1.seed, s2.seed);
      expect(s1.variant, s2.variant);
    }
  });

  group('Sudoku', () {
    for (final variant in GameKind.sudoku.variants.map((v) => v.id)) {
      for (final d in Difficulty.values) {
        test('$variant / ${d.name} : valide et unique', () {
          final p = SudokuEngine.generate(
            session(GameKind.sudoku, d, variant.hashCode ^ d.index, variant),
          );
          final peers = buildPeers(p.spec);
          for (var i = 0; i < p.spec.cellCount; i++) {
            expect(p.solution[i], inInclusiveRange(1, p.spec.size));
            for (final q in peers[i]) {
              expect(p.solution[q], isNot(p.solution[i]));
            }
            if (p.givens[i] != 0) expect(p.givens[i], p.solution[i]);
          }
          expect(SudokuSolver(p.spec).countSolutions(p.givens), 1);
        });
      }
    }
  });

  group('Sommes', () {
    for (final d in Difficulty.values) {
      test(d.name, () {
        for (var seed = 0; seed < 5; seed++) {
          final p = NumberSumEngine.generate(
            session(GameKind.numberSum, d, seed),
          );
          final n = p.size;
          for (var r = 0; r < n; r++) {
            var sum = 0;
            for (var c = 0; c < n; c++) {
              if (p.keep[r * n + c]) sum += p.values[r * n + c];
            }
            expect(sum, p.rowTargets[r]);
          }
          expect(NumberSumEngine.countSolutions(p), greaterThanOrEqualTo(1));
        }
      });
    }
  });

  group('Rois', () {
    for (final d in Difficulty.values) {
      test('${d.name} : solution unique et valide', () {
        for (var seed = 0; seed < 5; seed++) {
          final p = KingsEngine.generate(session(GameKind.kings, d, seed));
          final n = p.size;
          expect(p.solution.toSet().length, n);
          expect(
            {for (var r = 0; r < n; r++) p.regions[r * n + p.solution[r]]}
                .length,
            n,
          );
          for (var r = 1; r < n; r++) {
            expect((p.solution[r] - p.solution[r - 1]).abs(), greaterThan(1));
          }
          expect(KingsEngine.countSolutions(n, p.regions), 1);
        }
      });
    }
  });

  group('Trait', () {
    for (final d in Difficulty.values) {
      test('${d.name} : chemin hamiltonien', () {
        final p = SnapEngine.generate(session(GameKind.snap, d, 7));
        final n = p.size;
        expect(p.path.toSet().length, n * n);
        for (var k = 1; k < p.path.length; k++) {
          expect(SnapEngine.adjacent(n, p.path[k - 1], p.path[k]), isTrue);
        }
        expect(p.numbers[p.path.first], 1);
        expect(p.numbers[p.path.last], p.lastNumber);
      });
    }
  });

  group('Tuyaux', () {
    for (final d in Difficulty.values) {
      test('${d.name} : la solution relie la source à l’arrivée', () {
        final p = PipesEngine.generate(session(GameKind.pipes, d, 3));
        final wet = PipesEngine.flow(p.size, p.solved, p.sourceCell);
        expect(wet.contains(p.sinkCell), isTrue);
        expect(wet.length, p.size * p.size);
        expect(p.checkpoints.every(wet.contains), isTrue);
      });
    }
  });

  group('Flèches', () {
    for (final (d, v) in [
      for (final d in Difficulty.values)
        for (final v in ['flat', 'relief']) (d, v),
    ]) {
      test('${d.name} $v : soluble, corps contigu et hors de sa route', () {
        final p = ArrowsEngine.generate(session(GameKind.arrows, d, 11, v));
        expect(p.relief, v == 'relief');
        // Le relief ne monte que vers le fond, d'un étage à la fois.
        final n0 = p.size;
        for (var i = 0; i < n0 * n0; i++) {
          final h = p.heights[i];
          if (h == 0) continue;
          for (final j in [
            if (i ~/ n0 < n0 - 1) i + n0,
            if (i % n0 < n0 - 1) i + 1,
          ]) {
            final f = p.heights[j];
            if (f == 0) continue;
            expect(f <= h, isTrue, reason: 'case $j plus haute que $i');
            expect(h - f <= 1, isTrue, reason: 'marche trop haute en $i');
          }
        }
        for (final a in p.arrows) {
          expect(a.cells.every((c) => p.mask[c]), isTrue);
          for (var k = 1; k < a.cells.length; k++) {
            final x = a.cells[k - 1], y = a.cells[k];
            final dist =
                (x ~/ p.size - y ~/ p.size).abs() +
                (x % p.size - y % p.size).abs();
            expect(dist, 1);
          }
        }
        expect(
          p.arrows.any((a) => a.cells.length >= (d == Difficulty.easy ? 2 : 3)),
          isTrue,
        );
        final n = p.size;
        final occ = List.filled(n * n, -1);
        for (final a in p.arrows) {
          for (final c in a.cells) {
            occ[c] = a.id;
          }
        }
        var left = p.arrows.length;
        var progress = true;
        while (left > 0 && progress) {
          progress = false;
          for (final a in p.arrows) {
            if (occ[a.head] != a.id) continue;
            if (ArrowsEngine.isClear(n, occ, a.head, a.dir)) {
              for (final c in a.cells) {
                occ[c] = -1;
              }
              left--;
              progress = true;
            }
          }
        }
        expect(left, 0);
      });
    }
  });

  group('Mahjong', () {
    for (final v in GameKind.mahjong.variants.map((v) => v.id)) {
      test('$v : faces par paires', () {
        final p = MahjongEngine.generate(
          session(GameKind.mahjong, Difficulty.medium, 5, v),
        );
        expect(p.tiles.length.isEven, isTrue);
        final counts = <int, int>{};
        for (final t in p.tiles) {
          counts[t.face] = (counts[t.face] ?? 0) + 1;
        }
        expect(counts.values.every((c) => c.isEven), isTrue);
        if (p.tiles.length >= 2 * faceCount) {
          expect(
            counts.length,
            faceCount,
            reason: 'toutes les faces présentes',
          );
        }
      });
    }
  });
}
