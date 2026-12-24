import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/features/nonogram/engine/nonogram_engine.dart';
import 'package:zen_puzzle_hub/features/nonogram/ui/nonogram_screen.dart';

void main() {
  testWidgets('Nonogram : glisser, croix, annuler et victoire sans exception', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    final session = GameSession(
      kind: GameKind.nonogram,
      type: SessionType.free,
      difficulty: Difficulty.easy,
      seed: 7,
      variant: 'standard',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(home: NonogramScreen(session: session)),
      ),
    );
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
    }
    final board = find.byKey(const ValueKey('nonogram-board'));
    final box = tester.getRect(board);
    // Un glissé horizontal sur la première ligne, puis un appui long.
    final g = await tester.startGesture(box.topLeft + const Offset(80, 60));
    await g.moveBy(const Offset(60, 0));
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));
    final hold = await tester.startGesture(box.topLeft + const Offset(80, 100));
    await tester.pump(const Duration(milliseconds: 500));
    await hold.up();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Annuler'));
    await tester.tap(find.text('Croix'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Nonogram : la solution gagne et l’image se révèle', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    final session = GameSession(
      kind: GameKind.nonogram,
      type: SessionType.free,
      difficulty: Difficulty.easy,
      seed: 11,
      variant: 'standard',
    );
    final puzzle = NonogramEngine.generate(session);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(home: NonogramScreen(session: session)),
      ),
    );
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
    }
    final box = tester.getRect(find.byKey(const ValueKey('nonogram-board')));
    final geo = NonogramGeo(puzzle);
    final cs = box.width / geo.units;
    final n = puzzle.size;
    for (var i = 0; i < n * n; i++) {
      if (!puzzle.solution[i]) continue;
      final at =
          box.topLeft +
          Offset((geo.gw + i % n + 0.5) * cs, (geo.gh + i ~/ n + 0.5) * cs);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('Respire'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
