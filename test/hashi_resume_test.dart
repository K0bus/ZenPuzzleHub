import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/hashi/engine/hashi_engine.dart';
import 'package:zen_puzzle_hub/features/hashi/state/hashi_controller.dart';

import 'harness/resume_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = freeSession(GameKind.hashi, Difficulty.medium, 21);
  final p = HashiEngine.generate(session);
  final used = [
    for (var e = 0; e < p.solution.length; e++)
      if (p.solution[e] > 0) e,
  ];

  HashiController played() => HashiController(p)
    ..cycle(used[0])
    ..cycle(used[1])
    ..cycle(used[1]);

  test('reprise, annulation puis victoire', () {
    final a = played();
    final b = HashiController(p);
    final untouched = stateOf(b);
    expect(b.resume(stored(a)), isTrue);
    expect(stateOf(b), stateOf(a));
    expect(b.fingerprint, a.fingerprint);
    while (b.canUndo) {
      b.undo();
    }
    expect(stateOf(b), untouched);
    b.resume(stored(a));
    b.undo();
    expect(b.counts[used[1]], 1);
    for (final e in used) {
      while (b.counts[e] != p.solution[e]) {
        b.cycle(e);
      }
    }
    expect(b.status, GameStatus.won);
  });

  test('sauvegarde étrangère ou abîmée refusée', () {
    final saved = stored(played());
    final other = HashiEngine.generate(
      freeSession(GameKind.hashi, Difficulty.medium, 22),
    );
    expect(HashiController(other).resume(saved), isFalse);
    final state = saved['state'] as Map<String, dynamic>;
    expectRefused(HashiController(p), saved, [
      {},
      {...state, 'counts': '1'},
      {...state, 'counts': '3' * p.edges.length},
      {...state, 'undo': <int>[]},
      {
        ...state,
        'undo': [9999, 0],
      },
    ]);
  });

  testWidgets('l’écran reprend la partie', (tester) async {
    await expectScreenResumes(tester, session, stored(played()));
  });

  testWidgets('glisser pose un pont sur une grille 13×13', (tester) async {
    // Seules les grilles de 13 cases de large sont aussi serrées.
    final big = freeSession(GameKind.hashi, Difficulty.expert, 5);
    final c = await openGame(tester, big) as HashiController;
    final q = c.puzzle;
    expect(q.width, 13);
    final box = tester.getRect(find.byType(CustomPaint).last);
    final cell = box.width / q.width;
    Offset at(int i) =>
        box.topLeft +
        Offset((q.islands[i].x + 0.5) * cell, (q.islands[i].y + 0.5) * cell);

    // Glissés par petits pas, comme un vrai doigt, dans les deux sens.
    for (final horizontal in [true, false]) {
      final e = q.edges.indexWhere((d) => d.horizontal == horizontal);
      final a = at(q.edges[e].a), b = at(q.edges[e].b);
      final g = await tester.startGesture(a);
      for (var k = 1; k <= 20; k++) {
        await g.moveTo(Offset.lerp(a, b, k / 20)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.counts[e], 1);
      c.undo();
    }

    // Un geste si rapide qu'un seul événement dépasse l'île visée.
    final e = q.edges.indexWhere((d) => d.horizontal);
    final a = at(q.edges[e].a), b = at(q.edges[e].b);
    final g = await tester.startGesture(a);
    await g.moveTo(b + Offset(cell, 0));
    await g.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.counts[e], 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
