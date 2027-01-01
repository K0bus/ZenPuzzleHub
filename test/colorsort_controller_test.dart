import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/features/colorsort/engine/colorsort_engine.dart';
import 'package:zen_puzzle_hub/features/colorsort/state/colorsort_controller.dart';
import 'package:zen_puzzle_hub/features/colorsort/ui/colorsort_painter.dart';
import 'package:zen_puzzle_hub/features/colorsort/ui/colorsort_screen.dart';

const _puzzle = ColorSortPuzzle(
  colors: 2,
  capacity: 2,
  tubes: [
    [0, 1],
    [1, 0],
    [],
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sélectionne, verse, annule', () {
    final c = ColorSortController(_puzzle);
    c.tap(0);
    expect(c.selected, 0);
    c.tap(2);
    expect(c.tubes, [
      [0],
      [1, 0],
      [1],
    ]);
    expect(c.moves, 1);
    c.undo();
    expect(c.tubes, _puzzle.tubes);
    expect(c.canUndo, isFalse);
  });

  test('un versement refusé ne change rien', () {
    final c = ColorSortController(_puzzle);
    c.tap(0);
    c.tap(1); // 1 sur 0 : impossible
    expect(c.tubes, _puzzle.tubes);
    expect(c.moves, 0);
    // Le tube touché, même plein, devient la nouvelle source, sans reproche.
    expect(c.selected, 1);
    expect(c.message, isNull);
    c.tap(2);
    expect(c.tubes, [
      [0, 1],
      [1],
      [0],
    ]);
  });

  test('un versement refusé ne vibre pas comme une erreur', () {
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            calls.add(call.arguments as String);
            return null;
          });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final c = ColorSortController(_puzzle)
      ..tap(0)
      ..tap(1);
    expect(calls.last, 'HapticFeedbackType.selectionClick');
    // Le dernier versement ne vibre pas : la fin de partie le fait.
    c
      ..tap(1)
      ..undo();
    for (final (a, b) in [(0, 2), (1, 0), (2, 1)]) {
      c.tap(a);
      calls.clear();
      c.tap(b);
      expect(calls.length, c.isOver ? 0 : 1);
    }
    expect(c.status, GameStatus.won);
  });

  test('libellé d\'accessibilité d\'un tube', () {
    expect(tubeLabel([0, 6], 2, 4), 'Tube 3, sommet bleu, 2 sur 4');
    expect(tubeLabel([], 0, 4), 'Tube 1, vide');
    expect(tubeLabel([4, 4], 1, 2), 'Tube 2, terminé, jade');
    expect(colorSortNames.length, colorSortPalette.length);
  });

  test('gagne en rangeant chaque couleur', () {
    final c = ColorSortController(_puzzle);
    for (final (a, b) in [(0, 2), (1, 0), (2, 1)]) {
      c.tap(a);
      c.tap(b);
    }
    expect(c.tubes, [
      [0, 0],
      [1, 1],
      <int>[],
    ]);
    expect(c.status, GameStatus.won);
  });

  test('le tube de renfort ne sert qu\'une fois', () {
    final c = ColorSortController(_puzzle)..addTube();
    expect(c.tubes.length, 4);
    c.addTube();
    expect(c.tubes.length, 4);
  });

  test('l\'indice propose un versement valide', () {
    final c = ColorSortController(_puzzle);
    final h = c.computeHint();
    expect(h.cells.length, 2);
    expect(
      ColorSortEngine.pourable(c.tubes, c.capacity, h.cells[0], h.cells[1]),
      greaterThan(0),
    );
  });

  testWidgets('Tri de tubes s\'affiche et se joue (haptique incluse)', (
    tester,
  ) async {
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments as String);
        }
        return null;
      },
    );
    tester.view.physicalSize = const Size(560, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    final session = GameSession(
      kind: GameKind.colorSort,
      type: SessionType.free,
      difficulty: Difficulty.expert,
      seed: 7,
      variant: 'standard',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(home: ColorSortScreen(session: session)),
      ),
    );
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
    }
    expect(find.text('Annuler'), findsOneWidget);
    // Touche le premier tube (plein de liquide) : il se soulève.
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is ColorSortPainter,
    );
    final painter =
        tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    final lay = SortLayout(
      tester.getSize(board),
      painter.tubes.length,
      painter.capacity,
    );
    await tester.tapAt(tester.getTopLeft(board) + lay.hit(0).center);
    await tester.pump(const Duration(milliseconds: 400));
    expect(haptics, isNotEmpty);
    // Un versement s'anime vraiment : le painter reçoit des valeurs à jour
    // à chaque image (régression : valeurs figées à la création).
    ColorSortPainter current() =>
        tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    final tubes = current().tubes;
    int? to;
    for (var j = 1; j < tubes.length && to == null; j++) {
      if (ColorSortEngine.pourable(tubes, current().capacity, 0, j) > 0) {
        to = j;
      }
    }
    if (to != null) {
      await tester.tapAt(tester.getTopLeft(board) + lay.hit(to).center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(current().pour, isNotNull);
      expect(current().pourT, inExclusiveRange(0, 1));
      // Le ticker borne chaque image à 50 ms : on avance par petits pas.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(current().pour, isNull);
    }
    await tester.tap(find.text('Formes'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });
}
