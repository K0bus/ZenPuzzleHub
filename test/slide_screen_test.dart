import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_engine.dart';
import 'package:zen_puzzle_hub/features/slide/ui/slide_screen.dart';

void main() {
  testWidgets('toucher ou glisser une tuile la déplace', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    final session = GameSession(
      kind: GameKind.slide,
      type: SessionType.free,
      difficulty: Difficulty.easy,
      seed: 3,
      variant: 'numbers',
    );
    final puzzle = SlideEngine.generate(session);
    final blank = puzzle.tiles.indexOf(0);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(home: SlideScreen(session: session)),
      ),
    );
    await tester.pump();
    expect(find.text('Coups : 0'), findsOneWidget);

    // Une voisine du vide : on la touche.
    final neighbor = SlideEngine.neighbors(blank, 3).first;
    final tile = puzzle.tiles[neighbor];
    final center = tester.getCenter(find.text('$tile').first);
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(find.text('Coups : 1'), findsOneWidget);

    // Puis on la fait glisser en retour, au doigt.
    final to = tester.getCenter(find.text('$tile').first);
    final delta = Offset(
      (neighbor % 3 - blank % 3) * 120.0,
      (neighbor ~/ 3 - blank ~/ 3) * 120.0,
    );
    await tester.dragFrom(to, delta);
    await tester.pumpAndSettle();
    expect(find.text('Coups : 2'), findsOneWidget);
  });
}
