import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/theme/app_theme.dart';
import 'package:zen_puzzle_hub/features/stats/stats_screen.dart';

void main() {
  testWidgets("l'écran de statistiques affiche ses trois onglets", (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(theme: AppTheme.light(), home: const StatsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Statistiques'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Sauvegarde'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sauvegarde'), findsOneWidget);

    await tester.tap(find.text('Calendrier'));
    await tester.pumpAndSettle();
    expect(find.text('Mois précédent'), findsNothing); // tooltip seulement
    expect(find.text('L'), findsOneWidget);
    // Un jour passé propose tous ses défis à rattraper.
    await tester.tap(find.byIcon(Icons.chevron_left_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    final total = GameKind.ordered.length;
    expect(find.textContaining('0 / $total terminés'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Rois'),
      findsOneWidget,
    );

    await tester.tap(find.text('Succès'));
    await tester.pumpAndSettle();
    expect(find.text('Premier pas'), findsOneWidget);
  });
}
