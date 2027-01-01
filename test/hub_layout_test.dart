import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/theme/app_theme.dart';
import 'package:zen_puzzle_hub/core/widgets/zen_ui.dart';
import 'package:zen_puzzle_hub/features/hub/challenges_screen.dart';
import 'package:zen_puzzle_hub/features/hub/game_routes.dart';
import 'package:zen_puzzle_hub/features/hub/game_sheet.dart';
import 'package:zen_puzzle_hub/features/hub/hub_screen.dart';
import 'package:zen_puzzle_hub/features/settings/settings_screen.dart';
import 'package:zen_puzzle_hub/features/stats/stats_screen.dart';

import 'harness/game_harness.dart';
import 'harness/resume_harness.dart';

/// Les écrans communs tiennent sur toutes les largeurs et tailles de texte :
/// un débordement lève une exception pendant le test.
void main() {
  const screens = <String, Widget>{
    'accueil': HubScreen(),
    'défis': ChallengesScreen(),
    'réglages': SettingsScreen(),
    'statistiques': StatsScreen(),
    'fiche Flèches': Scaffold(body: GameSheet(kind: GameKind.arrows)),
    'fiche Mahjong': Scaffold(body: GameSheet(kind: GameKind.mahjong)),
  };
  for (final screen in screens.entries) {
    for (final width in const [320.0, 360.0, 412.0, 800.0]) {
      for (final scale in const [1.0, 1.5]) {
        testWidgets('${screen.key} en $width px, texte ×$scale', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 700);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          SharedPreferences.setMockInitialValues({});
          final store = await PrefsStore.open();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [prefsStoreProvider.overrideWithValue(store)],
              child: MaterialApp(
                theme: AppTheme.light(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: screen.value,
              ),
            ),
          );
          await tester.pumpAndSettle();
          for (var i = 0; i < 12; i++) {
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -400),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        });
      }
    }
  }

  testWidgets('la ligne de progression ne coupe aucun texte à 320 px', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: SizedBox(
            width: 280,
            child: ProgressLine(
              label: '12 coups',
              value: 0.5,
              trailing: 'objectif 12',
            ),
          ),
        ),
      ),
    );
    for (final text in ['12 coups', 'objectif 12']) {
      final p = tester.renderObject<RenderParagraph>(find.text(text));
      expect(p.didExceedMaxLines, isFalse);
      expect(p.size.width, greaterThanOrEqualTo(p.getMaxIntrinsicWidth(100)));
    }
  });

  Future<void> show(
    WidgetTester tester,
    Widget screen,
    Size size,
    double scale,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('les cartes de jeu gardent leurs proportions', (tester) async {
    for (final width in const [550.0, 700.0, 800.0]) {
      await show(tester, const HubScreen(), Size(width, 1280), 1);
      await tester.pumpAndSettle();
      final card = tester.getSize(
        find
            .ancestor(
              of: find.text('Niv. 1').first,
              matching: find.byType(ZenCard),
            )
            .first,
      );
      expect(card.width / card.height, closeTo(1.25, 0.01), reason: '$width');
    }
  });

  testWidgets('le titre tient pendant la préparation de la grille', (
    tester,
  ) async {
    final session = freeSession(GameKind.numberSum, Difficulty.easy, 21);
    await show(tester, gameScreen(session), const Size(320, 568), 2);
    expect(find.text('Préparation de la grille…'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  // En dernier : mesurer avec Roboto, la police d'Android, change la suite.
  group('avec Roboto', () {
    setUpAll(loadRoboto);
    testWidgets('accueil en paysage, plus grand texte possible', (
      tester,
    ) async {
      await show(tester, const HubScreen(), const Size(740, 360), 2.6);
      await tester.pumpAndSettle();
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -250));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });
}
