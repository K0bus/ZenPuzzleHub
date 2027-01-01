import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/kings/engine/kings_engine.dart';
import 'package:zen_puzzle_hub/features/kings/state/kings_controller.dart';

import 'harness/open_resumed_game.dart';

GameSession session(int seed) => GameSession(
  kind: GameKind.kings,
  type: SessionType.free,
  difficulty: Difficulty.easy,
  seed: seed,
  variant: GameKind.kings.variants.first.id,
);

KingsController open(int seed) =>
    KingsController(KingsEngine.generate(session(seed)));

Map<String, dynamic> saved(GameController c) =>
    jsonDecode(jsonEncode(c.snapshot())) as Map<String, dynamic>;

String stateOf(GameController c) => jsonEncode(c.snapshot()['state']);

/// Un roi, une erreur, un rond et un trait de ronds.
void play(KingsController c) {
  final n = c.size;
  c.longPress(c.puzzle.solution[0]);
  final free = [
    for (var i = 0; i < n * n; i++)
      if (!c.puzzle.isKing(i) && c.isOpen(i)) i,
  ];
  c.longPress(free.last);
  c.tap(free[0]);
  c.beginStroke();
  c.paintDot(free[1], add: true);
  c.paintDot(free[2], add: true);
  c.endStroke();
  c.tap(free[0]);
}

void finish(KingsController c) {
  for (var r = 0; r < c.size; r++) {
    c.longPress(r * c.size + c.puzzle.solution[r]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('une partie reprise retrouve son état, s’annule et se termine', () {
    final a = open(7);
    play(a);
    final b = open(7);
    expect(b.resume(saved(a)), isTrue);
    expect(stateOf(b), stateOf(a));
    expect(b.mistakes, a.mistakes);
    expect(b.lives, a.lives);
    while (a.canUndo) {
      a.undo();
      b.undo();
      expect(stateOf(b), stateOf(a));
    }
    expect(b.canUndo, isFalse);
    finish(b);
    expect(b.status, GameStatus.won);
  });

  test('l’empreinte reste la même pendant la partie', () {
    final c = open(7);
    final print = c.fingerprint;
    play(c);
    expect(c.fingerprint, print);
    expect(open(8).fingerprint, isNot(print));
  });

  test('la sauvegarde d’une autre grille est refusée', () {
    final a = open(7);
    play(a);
    final b = open(8);
    final before = stateOf(b);
    expect(b.resume(saved(a)), isFalse);
    expect(stateOf(b), before);
  });

  test('un état abîmé est refusé et laisse la partie intacte', () {
    final a = open(7);
    play(a);
    final state = saved(a)['state'] as Map<String, dynamic>;
    final king = a.puzzle.solution[0];
    final marks = [for (final m in a.marks) m.index];
    final patches = <Map<String, dynamic>>[
      {
        'marks': [0, 1],
      },
      {'marks': List.of(marks)..[king == 0 ? 1 : 0] = KingMark.king.index},
      {'marks': List.of(marks)..[king == 0 ? 1 : 0] = 9},
      {
        'marks': [
          for (var i = 0; i < marks.length; i++)
            a.puzzle.isKing(i) ? KingMark.king.index : 0,
        ],
      },
      {
        'undo': [<int>[]],
      },
      {
        'undo': [
          [king * 2],
        ],
      },
      {
        'undo': [
          [9999],
        ],
      },
      {'undo': 'non'},
    ];
    for (final patch in patches) {
      final b = open(7);
      final before = stateOf(b);
      final broken = {
        ...saved(a),
        'state': {...state, ...patch},
      };
      expect(b.resume(broken), isFalse, reason: '$patch');
      expect(stateOf(b), before);
      expect(b.mistakes, 0);
    }
  });

  testWidgets('l’écran s’ouvre sur la partie reprise', (tester) async {
    final a = open(7);
    play(a);
    final c = await openResumedGame(tester, session(7).withSave(saved(a)));
    expect(c.resumed, isTrue);
    expect(stateOf(c), stateOf(a));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
