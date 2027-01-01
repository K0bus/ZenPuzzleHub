import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/binary/engine/binary_engine.dart';
import 'package:zen_puzzle_hub/features/binary/state/binary_controller.dart';

import 'harness/open_resumed_game.dart';

GameSession session(int seed) => GameSession(
  kind: GameKind.binary,
  type: SessionType.free,
  difficulty: Difficulty.easy,
  seed: seed,
  variant: GameKind.binary.variants.first.id,
);

BinaryController open(int seed) =>
    BinaryController(BinaryEngine.generate(session(seed)));

Map<String, dynamic> saved(GameController c) =>
    jsonDecode(jsonEncode(c.snapshot())) as Map<String, dynamic>;

String stateOf(GameController c) => jsonEncode(c.snapshot()['state']);

/// Quelques coups, dont une lune et une faute encore en attente.
void play(BinaryController c) {
  final empty = [
    for (var i = 0; i < c.cells.length; i++)
      if (!c.isGiven(i)) i,
  ];
  c.tap(empty[0]);
  c.tap(empty[1]);
  c.tap(empty[1]);
  for (final i in empty.skip(2)) {
    c.tap(i);
    if (c.conflicts.isNotEmpty) return;
  }
}

void finish(BinaryController c) {
  for (var i = 0; i < c.cells.length; i++) {
    while (c.cells[i] != c.puzzle.solution[i]) {
      c.tap(i);
    }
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
    final patches = <Map<String, dynamic>>[
      {
        'cells': [0, 1],
      },
      {'cells': List.filled(a.cells.length, 7)},
      {'cells': List.of(a.cells)..[given] = 0},
      {'cells': a.puzzle.solution},
      {
        'undo': [0],
      },
      {
        'undo': [9999, 0],
      },
      {'undo': <int>[], 'open': true},
      {'open': 3},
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

  test('la faute en attente survit à la reprise', () {
    final a = open(7);
    play(a);
    expect(a.conflicts, isNotEmpty);
    expect(a.mistakes, 0);
    final last = a.lastChanged!;
    final other = [
      for (var i = 0; i < a.cells.length; i++)
        if (!a.isGiven(i) && i != last) i,
    ].first;
    // Laissée en conflit : comptée au coup suivant.
    final b = open(7)..resume(saved(a));
    b.tap(other);
    expect(b.mistakes, 1);
    // Corrigée par la suite du même tour : pas de faute.
    final d = open(7)..resume(saved(a));
    while (d.cells[last] != 0) {
      d.tap(last);
    }
    d.tap(other);
    expect(d.mistakes, 0);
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
