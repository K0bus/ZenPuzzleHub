import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/widgets/game_scaffold.dart';
import 'package:zen_puzzle_hub/features/hub/game_routes.dart';

/// La sauvegarde de [c], telle que relue depuis le stockage.
Map<String, dynamic> roundTrip(GameController c) =>
    jsonDecode(jsonEncode(c.snapshot())) as Map<String, dynamic>;

/// L'état du joueur en texte, pour comparer deux parties.
String stateOf(GameController c) => jsonEncode(c.snapshot()['state']);

/// Ouvre l'écran de [session] avec la partie [c] et vérifie qu'il reprend
/// exactement cet état, sans exception. Renvoie le contrôleur de l'écran.
Future<GameController> openSaved(
  WidgetTester tester,
  GameSession session,
  GameController c,
) async {
  tester.view.physicalSize = const Size(411, 891);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final store = await PrefsStore.open();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [prefsStoreProvider.overrideWithValue(store)],
      child: MaterialApp(home: gameScreen(session.withSave(roundTrip(c)))),
    ),
  );
  for (var i = 0; i < 100; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
  }
  final shown = tester
      .widget<GameScaffold>(find.byType(GameScaffold))
      .controller;
  expect(shown.resumed, isTrue);
  expect(stateOf(shown), stateOf(c));
  // Aucune intro ni célébration à la réouverture : rien n'est en mouvement.
  await tester.pump(const Duration(milliseconds: 600));
  expect(tester.takeException(), isNull);
  return shown;
}
