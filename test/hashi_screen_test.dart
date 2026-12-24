import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/features/hashi/engine/hashi_engine.dart';
import 'package:zen_puzzle_hub/features/hashi/ui/hashi_screen.dart';

void main() {
  testWidgets('toucher puis glisser relie deux îles', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    final session = GameSession(
      kind: GameKind.hashi,
      type: SessionType.free,
      difficulty: Difficulty.easy,
      seed: 99,
      variant: 'standard',
    );
    final p = HashiEngine.generate(session);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(home: HashiScreen(session: session)),
      ),
    );
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
    }
    expect(find.textContaining('îles comblées'), findsOneWidget);

    final paint = find.byType(CustomPaint).last;
    final box = tester.getRect(paint);
    final cell = box.width / p.width;
    Offset at(int i) =>
        box.topLeft +
        Offset((p.islands[i].x + 0.5) * cell, (p.islands[i].y + 0.5) * cell);

    final e = p.solution.indexWhere((n) => n > 0);
    final ed = p.edges[e];
    await tester.tapAt(at(ed.a));
    await tester.tapAt(at(ed.b));
    await tester.pump(const Duration(milliseconds: 600));
    // Glisser de a vers b ajoute un second pont.
    final g = await tester.startGesture(at(ed.a));
    await g.moveTo(at(ed.b));
    await g.up();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });
}
