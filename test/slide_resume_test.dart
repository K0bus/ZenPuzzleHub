import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_engine.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_solver.dart';
import 'package:zen_puzzle_hub/features/slide/state/slide_controller.dart';
import 'package:zen_puzzle_hub/features/slide/ui/slide_screen.dart';

GameSession session(int seed) => GameSession(
  kind: GameKind.slide,
  type: SessionType.free,
  difficulty: Difficulty.medium,
  seed: seed,
  variant: 'numbers',
);

SlideController open(int seed) =>
    SlideController(SlideEngine.generate(session(seed)));

Map<String, dynamic> saved(GameController c) =>
    jsonDecode(jsonEncode(c.snapshot())) as Map<String, dynamic>;

/// Six coups utiles.
void playSome(SlideController c) {
  for (final cell in SlideSolver.solve(c.tiles, c.size)!.take(6)) {
    c.move(cell);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reprendre, annuler, puis terminer', () {
    final a = open(4);
    expect(a.saveState(), open(4).saveState());
    final print = a.fingerprint;
    playSome(a);
    expect(a.fingerprint, print);

    final b = open(4);
    expect(b.resume(saved(a)), isTrue);
    expect(b.tiles, a.tiles);
    expect(b.moves, 6);
    expect(jsonEncode(b.snapshot()['state']), jsonEncode(a.saveState()));

    a.undo();
    b.undo();
    expect(b.tiles, a.tiles);
    expect(b.moves, 5);
    while (b.status == GameStatus.playing) {
      b.showHint();
      b.move(b.hint!.cells.single);
    }
    expect(b.status, GameStatus.won);
  });

  test('autre grille ou état abîmé : rien ne change', () {
    final a = open(4);
    playSome(a);
    expect(open(5).resume(saved(a)), isFalse);

    final start = open(4);
    final solution = SlideSolver.solve(start.tiles, start.size)!;
    for (final blanks in <Object?>[
      null,
      <int>[],
      [99],
      [(start.blank + 1) % 16], // ne part pas de la bonne case vide
      [start.blank, start.blank],
      [start.blank, -1],
      [start.blank, 16],
      [start.blank, 'x'],
      [start.blank, ...solution], // déjà gagnée
    ]) {
      final json = saved(a)..['state'] = {'blanks': blanks};
      final c = open(4);
      expect(c.resume(json), isFalse, reason: '$blanks');
      expect(c.tiles, start.tiles);
      expect(c.moves, 0);
      expect(c.canUndo, isFalse);
    }
  });

  testWidgets('l’écran rouvre la partie sans rien animer', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    final a = open(4);
    playSome(a);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          home: SlideScreen(session: session(4).withSave(saved(a))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Coups : 6'), findsOneWidget);
  });
}
