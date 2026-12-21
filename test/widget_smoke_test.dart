import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/app.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/features/hub/game_routes.dart';

Future<Widget> app({Widget? home}) async {
  SharedPreferences.setMockInitialValues({});
  final store = await PrefsStore.open();
  return ProviderScope(
    overrides: [prefsStoreProvider.overrideWithValue(store)],
    child: home == null ? const ZenPuzzleApp() : MaterialApp(home: home),
  );
}

void main() {
  testWidgets('le hub affiche tous les jeux', (tester) async {
    await tester.pumpWidget(await app());
    await tester.pumpAndSettle();
    expect(find.text('Zen Puzzle Hub'), findsOneWidget);
    expect(find.text('Défis'), findsOneWidget);
    expect(find.text('Niveau 1'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sudoku'), 200);
    expect(find.text('Number Sum'), findsOneWidget);
  });

  for (final kind in GameKind.values) {
    testWidgets('${kind.title} se génère et s’affiche', (tester) async {
      final session = GameSession(
        kind: kind,
        type: SessionType.free,
        difficulty: Difficulty.easy,
        seed: 1234,
        variant: kind.variants.first.id,
      );
      await tester.pumpWidget(await app(home: gameScreen(session)));
      // La génération tourne dans un isolat : on laisse le temps réel passer.
      for (var i = 0; i < 50; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
      }
      expect(find.text('Préparation de la grille…'), findsNothing);
      expect(find.text(kind.title), findsWidgets);
      await tester.tap(find.byIcon(Icons.lightbulb_outline_rounded));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
