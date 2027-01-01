import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/theme/app_theme.dart';
import 'package:zen_puzzle_hub/features/hub/challenges_screen.dart';
import 'package:zen_puzzle_hub/features/hub/game_sheet.dart';
import 'package:zen_puzzle_hub/features/hub/hub_screen.dart';
import 'package:zen_puzzle_hub/features/settings/settings_screen.dart';
import 'package:zen_puzzle_hub/features/stats/stats_screen.dart';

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
}
