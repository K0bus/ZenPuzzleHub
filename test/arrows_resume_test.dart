import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/arrows/engine/arrows_engine.dart';
import 'package:zen_puzzle_hub/features/arrows/state/arrows_controller.dart';

import 'harness/saved_game_harness.dart';

/// Sort les flèches dans l'ordre inverse de leur pose (toujours possible).
void solve(ArrowsController c, {int max = 1000}) {
  for (final a in c.puzzle.arrows.reversed) {
    if (c.removed.contains(a.id)) continue;
    if (max-- <= 0) return;
    expect(c.tapCell(a.head), isTrue);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final variant in GameKind.arrows.variants) {
    test('reprise : ${variant.label}', () {
      final p = ArrowsEngine.generate(
        freeSession(
          GameKind.arrows,
          difficulty: Difficulty.hard,
          variant: variant.id,
        ),
      );
      final a = ArrowsController(p);
      solve(a, max: 4);
      final stuck = p.arrows.where(
        (x) => !a.removed.contains(x.id) && !a.isFree(x),
      );
      a.tapCell(stuck.first.head);
      final b = ArrowsController(p);
      expect(b.resume(saved(a)), isTrue);
      expect(stateOf(b), stateOf(a));
      expect(b.fingerprint, ArrowsController(p).fingerprint);
      expect(b.occupied, a.occupied);
      expect(b.lives, 4);
      expect(b.blocked, isNull);
      solve(b);
      expect(b.status, GameStatus.won);
    });
  }

  test('sauvegarde d’une autre grille ou abîmée : refusée', () {
    final p = ArrowsEngine.generate(freeSession(GameKind.arrows));
    final other = ArrowsController(
      ArrowsEngine.generate(freeSession(GameKind.arrows, seed: 8)),
    );
    expect(ArrowsController(p).resume(saved(other)), isFalse);
    final last = p.arrows.last.id;
    final stuck = ArrowsController(p);
    for (final removed in <Object?>[
      null,
      ['a'],
      [-1],
      [p.arrows.length],
      [last, last],
      [p.arrows.firstWhere((a) => !stuck.isFree(a)).id],
      [for (final a in p.arrows.reversed) a.id],
    ]) {
      expectRejected(ArrowsController(p), {'removed': removed});
    }
  });

  testWidgets('l’écran reprend la partie sans rien animer', (tester) async {
    final session = freeSession(GameKind.arrows);
    final a = ArrowsController(ArrowsEngine.generate(session));
    solve(a, max: 2);
    final c = await openGame(tester, session.withSave(saved(a)));
    expect(c.resumed, isTrue);
    expect(stateOf(c), stateOf(a));
    expect(find.text('${a.left} flèches'), findsOneWidget);
    await tester.pumpAndSettle();
    await closeGame(tester);
  });

  testWidgets('le lecteur d’écran lit et touche les cases', (tester) async {
    final semantics = tester.ensureSemantics();
    final c = await openGame(
      tester,
      freeSession(GameKind.arrows),
    ) as ArrowsController;
    final head = c.puzzle.arrows.last.head, n = c.size;
    final place = 'Ligne ${head ~/ n + 1}, colonne ${head % n + 1}';
    final cell = find.semantics.byLabel(RegExp('^$place,'));
    expect(cell.evaluate().single.label, contains('pointe de flèche'));
    tester.semantics.tap(cell);
    await tester.pumpAndSettle();
    expect(c.removed, {c.puzzle.arrows.last.id});
    expect(cell.evaluate().single.label, '$place, vide');
    semantics.dispose();
    await closeGame(tester);
  });
}
