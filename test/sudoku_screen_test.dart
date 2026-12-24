import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/features/sudoku/ui/sudoku_screen.dart';

void main() {
  testWidgets('le sudoku s’affiche dès la première frame, sans chargement', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    final session = GameSession.free(
      GameKind.sudoku,
      Difficulty.easy,
      'classic9',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(home: SudokuScreen(session: session)),
      ),
    );
    expect(find.text('Préparation de la grille…'), findsNothing);
    expect(find.text('9'), findsWidgets); // pavé de chiffres
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
