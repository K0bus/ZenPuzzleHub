import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/features/mahjong/engine/mahjong_engine.dart';
import 'package:zen_puzzle_hub/features/mahjong/state/mahjong_controller.dart';

MahjongPuzzle board(
  List<(int, int, int, int)> tiles, {
  List<Belt> belts = const [],
}) => MahjongPuzzle(
  tiles: [
    for (final (i, (x, y, z, face)) in tiles.indexed)
      MahjongTile(id: i, slot: TileSlot(x, y, z), face: face),
  ],
  belts: belts,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('mélanger efface l’indice affiché', () {
    final c = MahjongController(
      board([(0, 0, 0, 1), (4, 0, 0, 1), (0, 4, 0, 2), (4, 4, 0, 2)]),
      1,
    );
    c.showHint();
    expect(c.hint, isNotNull);
    c.shuffle();
    expect(c.hint, isNull);
    expect(c.lives, 2);
  });

  test('deux dernières tuiles empilées : libérées, sans perdre de vie', () {
    final c = MahjongController(board([(0, 0, 0, 1), (0, 0, 1, 1)]), 1);
    expect(c.released, isTrue);
    expect(c.noMoves, isFalse);
    expect(c.message, contains('libérées'));
    c.shuffle();
    expect(c.lives, 3, reason: 'rien à mélanger, rien à payer');
    expect(c.computeHint().cells, hasLength(2));
    c.tap(1);
    c.tap(0);
    expect(c.status, GameStatus.won);
  });

  test('pile isolée : mélanger reste utile et la partie se finit', () {
    // Trois tuiles empilées et une seule à côté : aucune répartition ne suit
    // les règles jusqu'au bout.
    for (var seed = 0; seed < 20; seed++) {
      final d = MahjongController(
        board([(0, 0, 0, 1), (0, 0, 1, 2), (0, 0, 2, 1), (6, 0, 0, 2)]),
        seed,
      );
      expect(d.noMoves, isTrue);
      d.shuffle();
      expect(d.lives, 2);
      expect(d.noMoves, isFalse);
      var guard = 0;
      while (!d.isOver && guard++ < 10) {
        final pair = d.computeHint().cells;
        expect(pair, hasLength(2));
        d.tap(pair[0]);
        d.tap(pair[1]);
      }
      expect(d.status, GameStatus.won);
    }
  });

  test('tapis roulants : une pile isolée se finit aussi', () {
    for (var seed = 0; seed < 20; seed++) {
      final c = MahjongController(
        board(
          [
            (0, 0, 0, 1),
            (0, 0, 1, 2),
            (0, 0, 2, 3),
            (6, 0, 0, 1),
            (8, 0, 0, 2),
            (10, 0, 0, 3),
          ],
          belts: const [
            Belt(tiles: [3, 4, 5], toRight: true),
          ],
        ),
        seed,
      );
      var guard = 0;
      while (!c.isOver && guard++ < 20) {
        final pair = c.computeHint().cells;
        if (pair.length < 2) {
          c.shuffle();
          continue;
        }
        c.tap(pair[0]);
        c.tap(pair[1]);
      }
      expect(c.status, GameStatus.won);
    }
  });

  test('la dernière paire ne vibre pas : la fin de partie le fait', () {
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            calls.add(call.arguments as String);
            return null;
          });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final c = MahjongController(board([(0, 0, 0, 1), (4, 0, 0, 1)]), 1)..tap(0);
    calls.clear();
    c.tap(1);
    expect(c.status, GameStatus.won);
    expect(calls, isEmpty);
  });
}
