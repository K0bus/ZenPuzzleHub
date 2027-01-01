import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/widgets/game_scaffold.dart';
import 'package:zen_puzzle_hub/features/hub/game_routes.dart';

/// Ouvre l'écran d'une session sauvegardée et rend son contrôleur.
Future<GameController> openResumedGame(
  WidgetTester tester,
  GameSession session,
) async {
  SharedPreferences.setMockInitialValues({});
  final store = await PrefsStore.open();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [prefsStoreProvider.overrideWithValue(store)],
      child: MaterialApp(home: gameScreen(session)),
    ),
  );
  final scaffold = find.byType(GameScaffold);
  for (var i = 0; i < 100 && scaffold.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 600));
  expect(tester.takeException(), isNull);
  return tester.widget<GameScaffold>(scaffold).controller;
}
