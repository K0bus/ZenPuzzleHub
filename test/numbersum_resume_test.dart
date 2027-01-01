import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/numbersum/engine/numbersum_engine.dart';
import 'package:zen_puzzle_hub/features/numbersum/state/numbersum_controller.dart';

import 'harness/resume_harness.dart';

GameSession make(int seed) => GameSession(
  kind: GameKind.numberSum,
  type: SessionType.free,
  difficulty: Difficulty.easy,
  seed: seed,
  variant: 'standard',
);

NumberSumController open(int seed) =>
    NumberSumController(NumberSumEngine.generate(make(seed)));

/// Quelques coups : une case gardée, une ligne réglée puis verrouillée, et
/// une erreur.
NumberSumController played(int seed) {
  final c = open(seed);
  final keep = c.puzzle.keep;
  for (final i in c.rowCells(1)) {
    if (!keep[i]) c.tap(i);
  }
  c.tap(c.rowCells(0).firstWhere((i) => keep[i]), longPress: true);
  c.toggleLock(c.rowLine(1));
  c.tap(c.rowCells(2).firstWhere((i) => keep[i]));
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reprise à l’identique, puis victoire', () {
    final c = played(3);
    addTearDown(c.dispose);
    final r = open(3);
    expect(r.resume(roundTrip(c)), isTrue);
    expect(stateOf(r), stateOf(c));
    expect(r.marks, c.marks);
    expect(r.isLineLocked(1), isTrue);
    expect(r.lives, 5);
    expect(r.mistakes, 1);
    expect(r.errorCell, isNull);
    for (var i = 0; i < r.marks.length; i++) {
      if (!r.puzzle.keep[i]) r.tap(i);
    }
    expect(r.status, GameStatus.won);
  });

  test('sauvegarde d’une autre grille ou abîmée : refusée', () {
    final c = played(3);
    addTearDown(c.dispose);
    final saved = roundTrip(c);
    expect(open(4).resume(saved), isFalse);
    final r = open(3);
    final before = stateOf(r);
    final state = saved['state'] as Map<String, dynamic>;
    final keep = r.puzzle.keep;
    for (final bad in <Map<String, dynamic>>[
      {
        ...state,
        'marks': [0],
      },
      {...state, 'marks': List.filled(keep.length, 7)},
      // Une case indispensable retirée.
      {
        ...state,
        'marks': List.filled(keep.length, 0)..[keep.indexOf(true)] = 2,
      },
      // Partie déjà finie.
      {
        ...state,
        'marks': [for (final k in keep) k ? 0 : 2],
      },
      // Ligne verrouillée sans avoir sa somme.
      {
        ...state,
        'locked': [0],
      },
      {
        ...state,
        'locked': [99],
      },
      {},
    ]) {
      expect(r.resume({...saved, 'state': bad}), isFalse);
      expect(stateOf(r), before);
    }
  });

  testWidgets('l’écran rouvre une partie en cours', (tester) async {
    final c = played(3);
    await openSaved(tester, make(3), c);
    c.dispose();
  });

  test('toucher une case gardée ne coûte rien', () {
    final c = open(3);
    final kept = c.puzzle.keep.indexOf(true);
    c.tap(kept, longPress: true);
    expect(c.marks[kept], CellMark.kept);
    c.tap(kept);
    expect(c.marks[kept], CellMark.kept);
    expect(c.lives, c.maxLives);
    // L'appui long retire toujours la marque.
    c.tap(kept, longPress: true);
    expect(c.marks[kept], CellMark.none);
  });

  test('la fin de partie ne vibre pas deux fois', () {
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
    final won = open(3);
    for (var i = 0; i < won.marks.length; i++) {
      calls.clear();
      if (!won.puzzle.keep[i]) won.tap(i);
      if (won.isOver) break;
    }
    expect(won.status, GameStatus.won);
    expect(calls, isEmpty);

    final lost = open(3);
    addTearDown(lost.dispose);
    final kept = lost.puzzle.keep.indexOf(true);
    for (var k = 0; k < lost.maxLives!; k++) {
      calls.clear();
      lost.tap(kept);
      expect(calls.length, lost.isOver ? 0 : 1);
    }
    expect(lost.status, GameStatus.lost);
  });
}
