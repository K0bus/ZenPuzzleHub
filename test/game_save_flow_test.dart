import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/engine/saved_games.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/progress/progress.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/widgets/game_scaffold.dart';
import 'package:zen_puzzle_hub/features/hub/game_routes.dart';
import 'package:zen_puzzle_hub/features/slide/state/slide_controller.dart';

const _session = GameSession(
  kind: GameKind.slide,
  type: SessionType.free,
  difficulty: Difficulty.easy,
  seed: 7,
  variant: 'numbers',
);

/// Parcours complet autour de l'écran de jeu : ouvrir, jouer, quitter,
/// reprendre, recommencer, gagner.
void main() {
  late ProviderContainer container;
  final nav = GlobalKey<NavigatorState>();

  Map<String, SavedGame> saves() => container.read(savedGamesProvider);

  SlideController game(WidgetTester tester) =>
      tester.widget<GameScaffold>(find.byType(GameScaffold).last).controller
          as SlideController;

  Future<void> start(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'tutorial.seen.slide': true});
    container = ProviderContainer(
      overrides: [
        prefsStoreProvider.overrideWithValue(await PrefsStore.open()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(navigatorKey: nav, home: const Text('hub')),
      ),
    );
  }

  Future<SlideController> open(WidgetTester tester, GameSession session) async {
    nav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => gameScreen(session)),
    );
    await tester.pumpAndSettle();
    return game(tester);
  }

  Future<void> quit(WidgetTester tester) async {
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('hub'), findsOneWidget);
  }

  /// Un coup toujours permis : la tuile voisine du vide.
  void play(SlideController c) {
    final b = c.blank;
    c.move(b % c.size == 0 ? b + 1 : b - 1);
  }

  void lifecycle(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);
  const leave = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ];
  const back = [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ];

  testWidgets('quitter garde la partie, reprendre la rend, recommencer '
      'l’oublie', (tester) async {
    await start(tester);
    await open(tester, _session);
    await quit(tester);
    expect(saves(), isEmpty, reason: 'rien joué');

    var c = await open(tester, _session);
    play(c);
    final tiles = List.of(c.tiles);
    await tester.pumpAndSettle();
    await quit(tester);
    final kept = savedFreeGame(saves(), GameKind.slide)!;

    c = await open(tester, kept.session);
    expect(c.resumed, isTrue);
    expect(c.tiles, tiles);

    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();
    expect(saves(), isEmpty);
    expect(game(tester).moves, 0);
    await quit(tester);
    expect(saves(), isEmpty);
  });

  testWidgets('l’arrière-plan garde la partie et arrête le chrono, la '
      'victoire l’efface', (tester) async {
    await start(tester);
    final c = await open(tester, _session);
    play(c);
    await tester.pump();
    lifecycle(tester, leave);
    expect(saves(), hasLength(1));
    final at = c.elapsed;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    expect(c.elapsed, at);
    lifecycle(tester, back);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    expect(c.elapsed, greaterThan(at));

    for (var i = 0; i < 300 && !c.isOver; i++) {
      c.move(c.computeHint().cells.first);
    }
    expect(c.isOver, isTrue);
    expect(saves(), isEmpty);
    expect(container.read(progressProvider).stats(GameKind.slide).wins, 1);
    lifecycle(tester, leave);
    lifecycle(tester, back);
    await quit(tester);
    expect(saves(), isEmpty);
    expect(container.read(progressProvider).stats(GameKind.slide).wins, 1);
  });

  testWidgets('une sauvegarde qui ne se reprend pas est oubliée en quittant', (
    tester,
  ) async {
    await start(tester);
    container.read(savedGamesProvider.notifier).save(_session, {
      'print': 1,
      'ms': 90000,
      'mistakes': 0,
      'state': const <String, dynamic>{},
    });
    final c = await open(tester, saves().values.single.session);
    expect(c.resumed, isFalse);
    await quit(tester);
    expect(saves(), isEmpty, reason: '« Reprendre » repartirait de zéro');
  });

  testWidgets('passer en arrière-plan juste après Recommencer ne ressuscite '
      'pas l’ancienne partie', (tester) async {
    await start(tester);
    final c = await open(tester, _session);
    play(c);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    lifecycle(tester, leave);
    expect(saves(), isEmpty);
    lifecycle(tester, back);
    await tester.pumpAndSettle();
  });
}
