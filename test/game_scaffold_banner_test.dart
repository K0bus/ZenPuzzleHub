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

class _Fake extends GameController {
  @override
  Hint computeHint() => const Hint('Un indice');

  @override
  int get fingerprint => 0;

  @override
  Map<String, dynamic> saveState() => const {};

  @override
  void restoreState(Map<String, dynamic> json) {}

  void speak(String t) {
    say(t);
    notifyListeners();
  }
}

void main() {
  for (final size in const [Size(800, 1280), Size(400, 760)]) {
    testWidgets('le plateau ne bouge pas quand un message apparaît $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final store = await PrefsStore.open();
      final c = _Fake();
      addTearDown(c.dispose);
      const key = Key('board');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [prefsStoreProvider.overrideWithValue(store)],
          child: MaterialApp(
            home: GameScaffold(
              session: GameSession(
                kind: GameKind.values.first,
                type: SessionType.free,
                difficulty: Difficulty.easy,
                seed: 1,
                variant: GameKind.values.first.variants.first.id,
              ),
              controller: c,
              board: const SizedBox(key: key, width: 100, height: 100),
              help: 'Aide',
              frame: BoardFrame.fill,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final before = tester.getRect(find.byKey(key));
      c.speak('Ce placement est interdit, essaie une autre case voisine.');
      await tester.pumpAndSettle();
      expect(find.textContaining('interdit'), findsOneWidget);
      expect(
        tester.getSemantics(find.textContaining('interdit')),
        isSemantics(isLiveRegion: true),
      );
      expect(tester.getRect(find.byKey(key)), before);
      c.showHint();
      await tester.pumpAndSettle();
      expect(find.text('Un indice'), findsOneWidget);
      expect(tester.getRect(find.byKey(key)), before);
      expect(tester.takeException(), isNull);
    });
  }
}
