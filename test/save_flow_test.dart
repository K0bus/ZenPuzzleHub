import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/app.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/engine/saved_games.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/tutorial/tutorial_prefs.dart';
import 'package:zen_puzzle_hub/core/widgets/game_scaffold.dart';
import 'package:zen_puzzle_hub/core/widgets/zen_ui.dart';
import 'package:zen_puzzle_hub/features/hub/game_routes.dart';
import 'package:zen_puzzle_hub/features/hub/hub_screen.dart';
import 'package:zen_puzzle_hub/features/lights/state/lights_controller.dart';
import 'package:zen_puzzle_hub/features/parcels/state/parcels_controller.dart';

const _session = GameSession(
  kind: GameKind.lights,
  type: SessionType.free,
  difficulty: Difficulty.hard,
  seed: 77,
  variant: 'standard',
);

void main() {
  late ProviderContainer container;

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    TutorialPrefs.markSeen(store, GameKind.lights);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: const ZenPuzzleApp(),
      ),
    );
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(
      tester.element(find.byType(HubScreen)),
    );
  }

  /// Attend la grille (générée dans un isolate) et renvoie son contrôleur.
  Future<LightsController> ready(WidgetTester tester) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(GameScaffold).evaluate().length == 1) break;
    }
    await tester.pumpAndSettle();
    return tester.widget<GameScaffold>(find.byType(GameScaffold)).controller
        as LightsController;
  }

  Future<LightsController> open(WidgetTester tester) {
    openGame(tester.element(find.byType(HubScreen)), _session);
    return ready(tester);
  }

  Future<void> back(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(GameScaffold))).pop();
    await tester.pumpAndSettle();
  }

  testWidgets('quitter garde la partie, l’accueil propose de la reprendre', (
    tester,
  ) async {
    await start(tester);
    final c = await open(tester);
    c.tap(3);
    final lit = List.of(c.lit);
    await back(tester);

    await tester.tap(find.text('Reprendre Lumières'));
    final again = await ready(tester);
    expect(again.resumed, isTrue);
    expect(again.lit, lit);
    expect(again.moves, 1);

    // Recommencer oublie la sauvegarde.
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump(const Duration(seconds: 1));
    expect((await ready(tester)).moves, 0);
    expect(container.read(savedGamesProvider), isEmpty);
    await back(tester);
    expect(find.text('Reprendre Lumières'), findsNothing);
  });

  testWidgets('une grille jamais touchée n’est pas gardée', (tester) async {
    await start(tester);
    await open(tester);
    await back(tester);
    expect(container.read(savedGamesProvider), isEmpty);
  });

  testWidgets('passer en arrière-plan garde la partie', (tester) async {
    await start(tester);
    (await open(tester)).tap(0);
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    expect(container.read(savedGamesProvider), hasLength(1));
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  });

  testWidgets('un aller-retour en arrière-plan n’écrit qu’une fois', (
    tester,
  ) async {
    await start(tester);
    final c = await open(tester);
    c.tap(0);
    final binding = tester.binding;
    const away = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    SavedGame? kept() =>
        savedFreeGame(container.read(savedGamesProvider), GameKind.lights);

    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    final first = kept();
    expect(first, isNotNull);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    for (final s in away.reversed.skip(1)) {
      binding.handleAppLifecycleStateChanged(s);
    }
    expect(kept(), same(first));
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    // Un coup de plus : la sauvegarde suivante le contient.
    c.tap(1);
    for (final s in away) {
      binding.handleAppLifecycleStateChanged(s);
    }
    expect(kept(), isNot(same(first)));
    for (final s in away.reversed.skip(1)) {
      binding.handleAppLifecycleStateChanged(s);
    }
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets(
    'tout annuler après un passage en arrière-plan oublie la partie',
    (tester) async {
      await start(tester);
      TutorialPrefs.markSeen(
        container.read(prefsStoreProvider),
        GameKind.parcels,
      );
      openGame(
        tester.element(find.byType(HubScreen)),
        const GameSession(
          kind: GameKind.parcels,
          type: SessionType.free,
          difficulty: Difficulty.easy,
          seed: 77,
          variant: 'standard',
        ),
      );
      await tester.pumpAndSettle();
      final c =
          tester.widget<GameScaffold>(find.byType(GameScaffold)).controller
              as ParcelsController;
      c
        ..tap(0)
        ..tap(1);
      final binding = tester.binding;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      expect(container.read(savedGamesProvider), hasLength(1));
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      c.undo();
      await back(tester);
      expect(container.read(savedGamesProvider), isEmpty);
    },
  );

  testWidgets('gagner efface la sauvegarde', (tester) async {
    await start(tester);
    final c = await open(tester);
    c.tap(3);
    await back(tester);
    expect(container.read(savedGamesProvider), hasLength(1));
    await tester.tap(find.text('Reprendre Lumières'));
    final again = await ready(tester);
    while (!again.isOver) {
      again.tap(again.computeHint().cells.first);
    }
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(container.read(savedGamesProvider), isEmpty);
    await back(tester);
    expect(container.read(savedGamesProvider), isEmpty);
  });

  testWidgets('une barre vide garde toute sa largeur', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            child: Column(children: [ZenBar(value: 0)]),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(ZenBar)).width, 200);
  });
}
