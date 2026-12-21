import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/mahjong/engine/mahjong_engine.dart';
import 'package:zen_puzzle_hub/features/mahjong/state/mahjong_controller.dart';

GameSession belts(int seed) => GameSession(
  kind: GameKind.mahjong,
  type: SessionType.free,
  difficulty: Difficulty.medium,
  seed: seed,
  variant: 'cross',
  twist: 'belts',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('la Croix a un tapis en haut (→) et un en bas (←)', () {
    final p = MahjongEngine.generate(belts(3));
    expect(p.belts, hasLength(2));
    expect(p.belts[0].toRight, isTrue);
    expect(p.belts[1].toRight, isFalse);
    for (final b in p.belts) {
      expect(b.tiles, hasLength(4));
      expect(b.tiles.every((t) => p.tiles[t].slot.z == 0), isTrue);
    }
  });

  test('sans tapis, rien ne bouge', () {
    final p = MahjongEngine.generate(
      GameSession(
        kind: GameKind.mahjong,
        type: SessionType.free,
        difficulty: Difficulty.medium,
        seed: 3,
        variant: 'cross',
      ),
    );
    expect(p.belts, isEmpty);
  });

  test('après une paire, le tapis du haut décale ses faces vers la droite', () {
    late MahjongController c;
    List<int>? pair;
    for (var seed = 1; pair == null; seed++) {
      c = MahjongController(MahjongEngine.generate(belts(seed)), seed);
      final top = c.puzzle.belts[0].tiles;
      final free = [
        for (var i = 0; i < c.present.length; i++)
          if (c.isFree(i) && !top.contains(i)) i,
      ];
      for (final a in free) {
        for (final b in free) {
          if (a < b && c.faces[a] == c.faces[b]) pair ??= [a, b];
        }
      }
    }
    final top = c.puzzle.belts[0].tiles;
    final before = [for (final t in top) c.faces[t]];
    c.tap(pair[0]);
    c.tap(pair[1]);
    expect(
      [for (final t in top) c.faces[t]],
      [before.last, ...before.take(before.length - 1)],
    );
    expect(c.beltMoves, 1);
  });

  for (final seed in [1, 2, 3, 4, 5, 6]) {
    test('une partie à tapis va jusqu’au bout (graine $seed)', () {
      final c = MahjongController(MahjongEngine.generate(belts(seed)), seed);
      var guard = 0;
      while (!c.isOver && guard++ < 500) {
        final pair = c.computeHint().cells;
        if (pair.length < 2) {
          c.shuffle();
          continue;
        }
        c.tap(pair[0]);
        c.tap(pair[1]);
      }
      expect(c.status, GameStatus.won);
    });
  }
}
