import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/mahjong/engine/mahjong_engine.dart';
import 'package:zen_puzzle_hub/features/mahjong/state/mahjong_controller.dart';

GameSession make(String variant, Difficulty d, int seed) => GameSession(
  kind: GameKind.mahjong,
  type: SessionType.free,
  difficulty: d,
  seed: seed,
  variant: variant,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final variants = GameKind.mahjong.variants.map((v) => v.id);

  for (final v in variants) {
    test('$v : peu de tuiles, plus grosses, croissant avec la difficulté', () {
      final counts = [
        for (final d in Difficulty.values)
          MahjongEngine.generate(make(v, d, 7)).tiles.length,
      ];
      for (final n in counts) {
        expect(n.isEven, isTrue);
        expect(n, inInclusiveRange(10, 44));
      }
      for (var k = 1; k < counts.length; k++) {
        expect(counts[k], greaterThanOrEqualTo(counts[k - 1]));
      }
      final slots = MahjongLayouts.byId(v);
      final cols =
          (slots.map((s) => s.x).reduce((a, b) => a > b ? a : b) -
                  slots.map((s) => s.x).reduce((a, b) => a < b ? a : b)) /
              2 +
          1;
      expect(cols, lessThanOrEqualTo(6));
    });

    for (final d in Difficulty.values) {
      test('$v / ${d.name} : toujours soluble', () {
        for (var seed = 1; seed <= 4; seed++) {
          final c = MahjongController(
            MahjongEngine.generate(make(v, d, seed)),
            seed,
          );
          var guard = 0;
          while (!c.isOver && guard++ < 200) {
            final pair = c.computeHint().cells;
            expect(pair, hasLength(2), reason: 'une paire reste jouable');
            c.tap(pair[0]);
            c.tap(pair[1]);
          }
          expect(c.status, GameStatus.won);
        }
      });
    }
  }

  test('les évènements d’animation sont signalés', () {
    final c = MahjongController(
      MahjongEngine.generate(make('pyramid', Difficulty.easy, 2)),
      2,
    );
    final blocked = [
      for (var i = 0; i < c.present.length; i++)
        if (!c.isFree(i)) i,
    ];
    expect(blocked, isNotEmpty);
    c.tap(blocked.first);
    expect(c.errorSeq, 1);
    expect(c.errorTile, blocked.first);
    expect(c.mistakes, 0, reason: 'erreur douce, sans pénalité');
    final pair = c.computeHint().cells;
    c.tap(pair[0]);
    c.tap(pair[1]);
    expect(c.removeSeq, 1);
    expect(c.lastPair, pair);
    c.shuffle();
    expect(c.shuffleSeq, 1);
  });
}
