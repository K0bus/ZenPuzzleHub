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
import 'package:zen_puzzle_hub/core/widgets/game_scaffold.dart';
import 'package:zen_puzzle_hub/features/hub/game_routes.dart';

GameSession freeSession(
  GameKind kind, {
  Difficulty difficulty = Difficulty.easy,
  int seed = 7,
  String? variant,
}) => GameSession(
  kind: kind,
  type: SessionType.free,
  difficulty: difficulty,
  seed: seed,
  variant: variant ?? kind.variants.first.id,
);

/// La sauvegarde telle qu'elle revient du stockage.
Map<String, dynamic> saved(GameController c) =>
    jsonDecode(jsonEncode(c.snapshot())) as Map<String, dynamic>;

String stateOf(GameController c) => jsonEncode(c.snapshot()['state']);

/// Une sauvegarde dont l'état est remplacé par [state] est refusée, et le
/// contrôleur reste comme neuf.
void expectRejected(GameController fresh, Object? state) {
  final before = stateOf(fresh);
  final json = saved(fresh)
    ..['state'] = state
    ..['mistakes'] = 2;
  expect(fresh.resume(json), isFalse, reason: '$state');
  expect(stateOf(fresh), before);
  expect(fresh.mistakes, 0);
  expect(fresh.resumed, isFalse);
}

/// Ouvre l'écran de [session] et attend que la grille soit prête.
Future<GameController> openGame(
  WidgetTester tester,
  GameSession session, {
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final store = await PrefsStore.open();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [prefsStoreProvider.overrideWithValue(store)],
      child: MaterialApp(home: gameScreen(session)),
    ),
  );
  for (var i = 0; i < 100; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
  }
  await tester.pump();
  return tester.widget<GameScaffold>(find.byType(GameScaffold)).controller;
}

/// Ferme l'écran et laisse finir les minuteurs.
Future<void> closeGame(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}
