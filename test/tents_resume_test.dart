import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/tents/engine/tents_engine.dart';
import 'package:zen_puzzle_hub/features/tents/state/tents_controller.dart';

import 'harness/resume_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = freeSession(GameKind.tents, Difficulty.medium, 21);
  final p = TentsEngine.generate(session);
  final tents = [
    for (var i = 0; i < p.tents.length; i++)
      if (p.tents[i]) i,
  ];
  final grass = [
    for (var i = 0; i < p.tents.length; i++)
      if (!p.tents[i] && !p.trees[i]) i,
  ];

  TentsController played() {
    final c = TentsController(p)
      ..tap(tents[0])
      ..tap(grass[0])
      ..tap(grass[0])
      ..dragStart(grass[1]);
    for (final i in grass.skip(2).take(4)) {
      c.dragOver(i);
    }
    return c..dragEnd();
  }

  test('reprise, annulation puis victoire', () {
    final a = played();
    final b = TentsController(p);
    final untouched = stateOf(b);
    expect(b.resume(stored(a)), isTrue);
    expect(stateOf(b), stateOf(a));
    expect(b.fingerprint, a.fingerprint);
    b.undo();
    expect(b.marks[grass[1]], TentMark.none);
    expect(b.marks[grass[0]], TentMark.grass);
    for (final t in tents.skip(1)) {
      b.tap(t);
    }
    expect(b.status, GameStatus.won);
    final c = TentsController(p)..resume(stored(a));
    while (c.canUndo) {
      c.undo();
    }
    expect(stateOf(c), untouched);
  });

  test('un glissé en cours n’est pas gardé ; annuler le termine', () {
    final a = TentsController(p)..tap(tents[0]);
    final before = stateOf(a);
    a
      ..dragStart(grass[0])
      ..dragOver(grass[1]);
    expect(stateOf(a), before);
    a.undo();
    expect(a.marks[grass[0]], TentMark.none);
    expect(a.marks[tents[0]], TentMark.tent);
    a.dragOver(grass[2]);
    expect(stateOf(a), before);
  });

  test('sauvegarde étrangère ou abîmée refusée', () {
    final saved = stored(played());
    final other = TentsEngine.generate(
      freeSession(GameKind.tents, Difficulty.medium, 22),
    );
    expect(TentsController(other).resume(saved), isFalse);
    final state = saved['state'] as Map<String, dynamic>;
    expectRefused(TentsController(p), saved, [
      {},
      {...state, 'marks': '01'},
      {...state, 'marks': '9' * p.tents.length},
      {...state, 'undo': []},
      {
        ...state,
        'undo': [
          [9999, 0],
        ],
      },
    ]);
  });

  test('l’indice signale d’abord l’herbe posée sur une vraie tente', () {
    final c = TentsController(p)
      ..tap(tents[2])
      ..tap(tents[2]);
    expect(c.marks[tents[2]], TentMark.grass);
    final h = c.computeHint();
    expect(h.cells, [tents[2]]);
    expect(h.message, contains('herbe'));
  });

  testWidgets('l’écran reprend la partie', (tester) async {
    await expectScreenResumes(tester, session, stored(played()));
  });

  testWidgets('un glissé rapide ne saute aucune case', (tester) async {
    final big = freeSession(GameKind.tents, Difficulty.expert, 3);
    final c = await openGame(tester, big) as TentsController;
    final n = c.size;
    final box = tester.getRect(find.byType(CustomPaint).last);
    final cs = box.width / (n + 1);
    Offset at(int r, int col) =>
        box.topLeft + Offset((col + 0.5) * cs, (r + 1.5) * cs);
    final row = List.generate(n, (r) => r).firstWhere((r) => !c.isTree(r * n));
    final g = await tester.startGesture(at(row, 0));
    await g.moveTo(at(row, n - 1));
    await g.up();
    await tester.pump();
    for (var col = 0; col < n; col++) {
      final i = row * n + col;
      expect(c.marks[i], c.isTree(i) ? TentMark.none : TentMark.grass);
    }
    c.undo();
    expect(c.marks.every((m) => m == TentMark.none), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('chaque case a un libellé à jour et une action', (tester) async {
    final semantics = tester.ensureSemantics();
    final c = await openGame(tester, session) as TentsController;
    final i = tents[0], n = c.size;
    final at = 'ligne ${i ~/ n + 1}, colonne ${i % n + 1}';
    tester.semantics.performAction(
      find.semantics.byLabel('$at, vide'),
      SemanticsAction.tap,
    );
    await tester.pump();
    expect(c.marks[i], TentMark.tent);
    expect(find.semantics.byLabel('$at, tente'), findsOne);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
