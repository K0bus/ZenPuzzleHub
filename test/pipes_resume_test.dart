import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/pipes/engine/pipes_engine.dart';
import 'package:zen_puzzle_hub/features/pipes/state/pipes_controller.dart';

import 'harness/saved_game_harness.dart';

/// Tourne les tuiles de la route comme prévu, au plus [max] fois.
void solve(PipesController c, {int max = 1000}) {
  final p = c.puzzle;
  for (final cell in p.route) {
    while (PipesEngine.movesToSolve(p.solved[cell], c.masks[cell]) > 0) {
      if (c.isOver || max-- <= 0) return;
      c.rotate(cell);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final d in [Difficulty.easy, Difficulty.expert]) {
    test('reprise : ${d.label}', () {
      final p = PipesEngine.generate(
        freeSession(GameKind.pipes, difficulty: d),
      );
      final a = PipesController(p);
      solve(a, max: 5);
      final b = PipesController(p);
      expect(b.resume(saved(a)), isTrue);
      expect(stateOf(b), stateOf(a));
      expect(b.fingerprint, a.fingerprint);
      expect(b.fingerprint, PipesController(p).fingerprint);
      expect(b.masks, a.masks);
      expect(b.taps, a.taps);
      expect(b.wet, a.wet);
      expect(b.movesLeft, a.movesLeft);
      b.undo();
      a.undo();
      expect(b.masks, a.masks);
      solve(b);
      expect(b.status, GameStatus.won);
    });
  }

  test('sauvegarde d’une autre grille ou abîmée : refusée', () {
    final session = freeSession(GameKind.pipes, difficulty: Difficulty.expert);
    final p = PipesEngine.generate(session);
    final other = PipesController(
      PipesEngine.generate(
        freeSession(GameKind.pipes, difficulty: Difficulty.expert, seed: 8),
      ),
    );
    expect(PipesController(p).resume(saved(other)), isFalse);
    final won = PipesController(p);
    solve(won);
    for (final turned in <Object?>[
      null,
      ['a'],
      [-1],
      [p.size * p.size],
      won.history,
      List.filled(p.maxMoves!, p.route.first),
    ]) {
      expectRejected(PipesController(p), {'turned': turned});
    }
  });

  testWidgets('l’écran reprend la partie, l’eau déjà en place', (tester) async {
    final session = freeSession(GameKind.pipes, difficulty: Difficulty.medium);
    final a = PipesController(PipesEngine.generate(session));
    solve(a, max: 5);
    final c =
        await openGame(tester, session.withSave(saved(a))) as PipesController;
    expect(c.resumed, isTrue);
    expect(stateOf(c), stateOf(a));
    expect(find.textContaining('Étapes'), findsOneWidget);
    // Annuler : la tuile revient, le coup est rendu, le plateau se calme.
    await tester.tap(find.byIcon(Icons.undo_rounded));
    await tester.pumpAndSettle();
    expect(c.moves, 4);
    await closeGame(tester);
  });

  testWidgets('sans étape obligatoire, pas de compteur d’étapes', (t) async {
    await openGame(t, freeSession(GameKind.pipes));
    expect(find.textContaining('Étapes'), findsNothing);
    expect(find.text('Arrivée à atteindre'), findsOneWidget);
    await closeGame(t);
  });

  testWidgets('le lecteur d’écran lit et tourne les tuiles', (tester) async {
    final semantics = tester.ensureSemantics();
    final c =
        await openGame(tester, freeSession(GameKind.pipes)) as PipesController;
    final cell = c.masks.indexWhere((m) => m != 15);
    final n = c.size;
    final place = RegExp('^Ligne ${cell ~/ n + 1}, colonne ${cell % n + 1},');
    final before = find.semantics.byLabel(place).evaluate().single.label;
    tester.semantics.tap(find.semantics.byLabel(place));
    await tester.pumpAndSettle();
    expect(c.moves, 1);
    final after = find.semantics.byLabel(place).evaluate().single.label;
    expect(after, isNot(before));
    semantics.dispose();
    await closeGame(tester);
  });
}
