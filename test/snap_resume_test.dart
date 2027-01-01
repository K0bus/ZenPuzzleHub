import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/snap/engine/snap_engine.dart';
import 'package:zen_puzzle_hub/features/snap/state/snap_controller.dart';

import 'harness/saved_game_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = freeSession(GameKind.snap);
  final p = SnapEngine.generate(session);

  SnapController played(int cells) {
    final c = SnapController(p)..start(p.path.first);
    p.path.take(cells).skip(1).forEach(c.moveTo);
    return c..end();
  }

  test('reprise : même trait, annulation possible, partie terminée', () {
    final a = played(9);
    final b = SnapController(p);
    expect(b.resume(saved(a)), isTrue);
    expect(stateOf(b), stateOf(a));
    expect(b.fingerprint, SnapController(p).fingerprint);
    b.undo();
    expect(b.trail, p.path.take(8));
    b.start(b.trail.last);
    p.path.skip(8).forEach(b.moveTo);
    expect(b.status, GameStatus.won);
  });

  test('sauvegarde d’une autre grille ou abîmée : refusée', () {
    final other = SnapController(
      SnapEngine.generate(freeSession(GameKind.snap, seed: 8)),
    );
    expect(SnapController(p).resume(saved(other)), isFalse);
    final first = p.path.first;
    for (final trail in <Object?>[
      null,
      ['a'],
      [-1],
      [p.path[1]],
      [first, first],
      [first, p.path[2]],
      [first, p.path[1], first],
      p.path,
    ]) {
      expectRejected(SnapController(p), {'trail': trail});
    }
  });

  testWidgets('l’écran reprend le trait, immobile', (tester) async {
    final a = played(9);
    final c = await openGame(tester, session.withSave(saved(a)));
    expect(c.resumed, isTrue);
    expect(stateOf(c), stateOf(a));
    expect(find.text('9 / 25 cases'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.hasRunningAnimations, isFalse);
    await closeGame(tester);
  });

  testWidgets('un geste rapide ne saute aucune case, puis tout se calme', (
    tester,
  ) async {
    final c = await openGame(tester, session) as SnapController;
    final n = c.size;
    final board = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_SnapPainter',
      ),
    );
    final cs = board.width / n;
    Offset at(int i) =>
        board.topLeft + Offset((i % n + 0.5) * cs, (i ~/ n + 0.5) * cs);
    // Un seul déplacement par coude du tracé, jamais case par case. Le doigt
    // se pose au bord de la première case, sans zone morte.
    final g = await tester.startGesture(
      at(p.path.first) + Offset(cs * 0.45, 0),
    );
    await g.moveTo(at(p.path.first));
    const count = 12;
    for (var k = 1; k < count; k++) {
      final bend =
          k == count - 1 ||
          p.path[k + 1] - p.path[k] != p.path[k] - p.path[k - 1];
      if (bend) await g.moveTo(at(p.path[k]));
    }
    expect(c.trail, p.path.take(count));
    await g.up();
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 5),
    );
    await closeGame(tester);
  });

  testWidgets('un second doigt ne tire pas le trait jusqu’à lui', (
    tester,
  ) async {
    final c = await openGame(tester, session) as SnapController;
    final n = c.size;
    final board = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_SnapPainter',
      ),
    );
    final cs = board.width / n;
    Offset at(int i) =>
        board.topLeft + Offset((i % n + 0.5) * cs, (i ~/ n + 0.5) * cs);
    final g = await tester.startGesture(at(p.path[0]));
    await g.moveTo(at(p.path[1]));
    expect(c.trail, p.path.take(2));
    // Une case à deux pas de la pointe, en ligne droite par une case libre.
    final head = p.path[1];
    final far = [
      for (final (d, ok) in [
        (1, head % n < n - 2),
        (-1, head % n > 1),
        (n, head ~/ n < n - 2),
        (-n, head ~/ n > 1),
      ])
        if (ok && head + d != p.path[0] && !p.numbers.containsKey(head + d))
          head + 2 * d,
    ].first;
    final palm = await tester.startGesture(at(far), pointer: 9);
    await palm.moveBy(const Offset(3, 3));
    await tester.pump();
    expect(c.trail, p.path.take(2));
    await palm.up();
    await g.up();
    await tester.pump(const Duration(seconds: 4));
    await closeGame(tester);
  });
}
