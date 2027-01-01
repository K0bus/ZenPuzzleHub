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

GameSession freeSession(GameKind kind, Difficulty difficulty, int seed) =>
    GameSession(
      kind: kind,
      type: SessionType.free,
      difficulty: difficulty,
      seed: seed,
      variant: 'standard',
    );

/// La sauvegarde de [c] telle qu'elle revient du stockage.
Map<String, dynamic> stored(GameController c) =>
    jsonDecode(jsonEncode(c.snapshot())) as Map<String, dynamic>;

String stateOf(GameController c) => jsonEncode(c.snapshot()['state']);

/// Vérifie que [c] refuse chaque état de [broken] sans rien changer.
void expectRefused(
  GameController c,
  Map<String, dynamic> saved,
  List<Map<String, dynamic>> broken,
) {
  final before = stateOf(c);
  for (final state in broken) {
    expect(c.resume({...saved, 'state': state}), isFalse, reason: '$state');
    expect(stateOf(c), before);
    expect(c.resumed, isFalse);
  }
}

/// Ouvre l'écran de [session] et attend que la grille soit prête.
Future<GameController> openGame(
  WidgetTester tester,
  GameSession session, {
  Size size = const Size(360, 640),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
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
  await tester.pump(const Duration(milliseconds: 600));
  return tester.widget<GameScaffold>(find.byType(GameScaffold)).controller;
}

/// Ouvre la sauvegarde [saved], vérifie la reprise, puis ferme l'écran.
Future<void> expectScreenResumes(
  WidgetTester tester,
  GameSession session,
  Map<String, dynamic> saved,
) async {
  final c = await openGame(tester, session.withSave(saved));
  expect(c.resumed, isTrue);
  expect(stateOf(c), jsonEncode(saved['state']));
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 2));
}

/// Ouvre l'écran de [session] avec la partie [c] et vérifie qu'il reprend
/// exactement cet état, sans exception. Renvoie le contrôleur de l'écran.
Future<GameController> openSaved(
  WidgetTester tester,
  GameSession session,
  GameController c,
) async {
  final shown = await openGame(
    tester,
    session.withSave(stored(c)),
    size: const Size(411, 891),
  );
  expect(shown.resumed, isTrue);
  expect(stateOf(shown), stateOf(c));
  expect(tester.takeException(), isNull);
  return shown;
}
