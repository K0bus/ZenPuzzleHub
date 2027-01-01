import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/flood/engine/flood_engine.dart';
import 'package:zen_puzzle_hub/features/flood/state/flood_controller.dart';

import 'harness/saved_game_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = freeSession(GameKind.flood);
  final p = FloodEngine.generate(session);

  test('reprise : même grille, annulation possible, partie terminée', () {
    final a = FloodController(p);
    p.solution.take(3).forEach(a.play);
    final print = a.fingerprint;
    final b = FloodController(p);
    expect(b.resume(saved(a)), isTrue);
    expect(stateOf(b), stateOf(a));
    expect(b.fingerprint, print);
    expect(b.cells, a.cells);
    expect(b.region, a.region);
    expect(b.movesLeft, a.movesLeft);
    b.undo();
    expect(b.moves, 2);
    a.undo();
    expect(b.cells, a.cells);
    p.solution.skip(2).forEach(b.play);
    expect(b.status, GameStatus.won);
  });

  test('sauvegarde d’une autre grille ou abîmée : refusée', () {
    final other = FloodController(
      FloodEngine.generate(freeSession(GameKind.flood, seed: 8)),
    );
    expect(FloodController(p).resume(saved(other)), isFalse);
    for (final moves in <Object?>[
      null,
      'x',
      ['a'],
      [-1],
      [p.colors],
      [p.cells[0]],
      p.solution,
      [for (var k = 0; k < p.budget; k++) (p.cells[0] + 1 + k) % p.colors],
    ]) {
      expectRejected(FloodController(p), {'moves': moves});
    }
    expectRejected(FloodController(p), null);
  });

  testWidgets('l’écran reprend la partie sans rien animer', (tester) async {
    final a = FloodController(p);
    p.solution.take(3).forEach(a.play);
    final c = await openGame(tester, session.withSave(saved(a)));
    expect(c.resumed, isTrue);
    expect(stateOf(c), stateOf(a));
    await tester.tap(find.byIcon(Icons.undo_rounded));
    await tester.pumpAndSettle();
    expect((c as FloodController).moves, 2);
    await closeGame(tester);
  });

  testWidgets('la palette suit le réglage global des formes', (tester) async {
    Finder shapes() => find.byWidgetPredicate(
      (w) => '${w.runtimeType}' == '_Palette' && (w as dynamic).shapes as bool,
    );
    await openGame(tester, session);
    expect(shapes(), findsNothing);
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pump();
    expect(shapes(), findsOneWidget);
    await closeGame(tester);

    await openGame(
      tester,
      session,
      prefs: {'flutter.settings.v1': '{"shapes":true}'},
    );
    expect(shapes(), findsOneWidget);
    await closeGame(tester);
  });
}
