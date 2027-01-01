import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_engine.dart';
import 'package:zen_puzzle_hub/features/sudoku/state/sudoku_controller.dart';

import 'harness/open_resumed_game.dart';

GameSession session(int seed) => GameSession(
  kind: GameKind.sudoku,
  type: SessionType.free,
  difficulty: Difficulty.easy,
  seed: seed,
  variant: 'classic9',
);

SudokuController open(int seed) =>
    SudokuController(SudokuEngine.generate(session(seed)));

Map<String, dynamic> saved(GameController c) =>
    jsonDecode(jsonEncode(c.snapshot())) as Map<String, dynamic>;

String stateOf(GameController c) => jsonEncode(c.snapshot()['state']);

/// Une erreur, des notes, deux chiffres posés et un effacement.
void play(SudokuController c) {
  final empty = [
    for (var i = 0; i < c.values.length; i++)
      if (!c.isGiven(i)) i,
  ];
  final s = c.puzzle.solution;
  c.select(empty[0]);
  c.input(s[empty[0]] == 1 ? 2 : 1);
  c.toggleNotes();
  for (final i in empty.take(4)) {
    c.select(i);
    c.input(s[empty[0]]);
    c.input(s[i] == 9 ? 8 : 9);
  }
  c.erase();
  c.toggleNotes();
  for (final i in empty.take(2)) {
    c.select(i);
    c.input(s[i]);
  }
}

void finish(SudokuController c) {
  for (var i = 0; i < c.values.length; i++) {
    c.select(i);
    if (c.values[i] == 0) c.input(c.puzzle.solution[i]);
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
    final given = a.puzzle.givens.indexWhere((v) => v != 0);
    final empty = a.values.indexOf(0);
    final solution = a.puzzle.solution;
    final patches = <Map<String, dynamic>>[
      {
        'values': [0, 1],
      },
      {'values': List.of(a.values)..[given] = 0},
      {'values': List.of(a.values)..[empty] = solution[empty] % 9 + 1},
      {'values': solution},
      {'notes': List.of(a.notes)..[given] = 1},
      {'notes': List.of(a.notes)..[empty] = 1 << 9},
      {
        'undo': [
          [empty],
        ],
      },
      {
        'undo': [
          [given, 0],
        ],
      },
      {
        'undo': [
          [-1, 0],
        ],
      },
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
