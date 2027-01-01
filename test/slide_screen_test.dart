import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/widgets/game_scaffold.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_engine.dart';
import 'package:zen_puzzle_hub/features/slide/state/slide_controller.dart';
import 'package:zen_puzzle_hub/features/slide/ui/slide_screen.dart';

void main() {
  final board = find.byWidgetPredicate(
    (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_SlidePainter',
  );

  Future<SlideController> open(
    WidgetTester tester, {
    String variant = 'numbers',
    bool reduced = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsStore.open();
    final session = GameSession(
      kind: GameKind.slide,
      type: SessionType.free,
      difficulty: Difficulty.easy,
      seed: 3,
      variant: variant,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: SlideScreen(session: session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scaffold = tester.widget<GameScaffold>(find.byType(GameScaffold));
    return scaffold.controller as SlideController;
  }

  double cellSize(WidgetTester tester) => tester.getSize(board).width / 3;

  Offset center(WidgetTester tester, int cell) =>
      tester.getTopLeft(board) +
      Offset(cell % 3 + 0.5, cell ~/ 3 + 0.5) * cellSize(tester);

  /// Une voisine du vide, et la direction (en cases) du vide vers elle.
  (int, Offset) neighbor(SlideController c) {
    final b = c.blank;
    final i = SlideEngine.neighbors(b, 3).first;
    return (i, Offset(i % 3 - b % 3 + 0.0, i ~/ 3 - b ~/ 3 + 0.0));
  }

  testWidgets('toucher ou glisser une tuile la déplace', (tester) async {
    final c = await open(tester);
    expect(find.text('Coups : 0'), findsOneWidget);

    // Une voisine du vide : on la touche.
    final blank = c.blank;
    final (cell, away) = neighbor(c);
    final tile = c.tiles[cell];
    await tester.tapAt(center(tester, cell));
    await tester.pumpAndSettle();
    expect(find.text('Coups : 1'), findsOneWidget);
    expect(c.tiles[blank], tile);

    // Puis on la fait glisser en retour, au doigt.
    await tester.dragFrom(center(tester, blank), away * cellSize(tester));
    await tester.pumpAndSettle();
    expect(find.text('Coups : 2'), findsOneWidget);
    expect(c.tiles[cell], tile);
  });

  testWidgets('glisser : court et lent revient, court et vif valide', (
    tester,
  ) async {
    final c = await open(tester);
    final (cell, away) = neighbor(c);
    final cs = cellSize(tester);

    // 40 px pour que le geste soit reconnu, puis un quart de case.
    final slow = await tester.startGesture(center(tester, cell));
    await slow.moveBy(-away * 40);
    for (var i = 1; i <= 10; i++) {
      await slow.moveBy(
        -away * cs * 0.025,
        timeStamp: Duration(milliseconds: 60 * i),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    await slow.up(timeStamp: const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    expect(c.moves, 0);

    await tester.flingFrom(center(tester, cell), -away * (40 + cs / 4), 1500);
    await tester.pumpAndSettle();
    expect(c.moves, 1);
  });

  testWidgets('une tuile bloquée refuse, sans compter de coup', (tester) async {
    final c = await open(tester);
    final stuck = [
      for (var i = 0; i < 9; i++)
        if (i != c.blank && !c.canSlide(i)) i,
    ].first;
    await tester.tapAt(center(tester, stuck));
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    await tester.dragFrom(center(tester, stuck), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(c.moves, 0);
  });

  testWidgets('animations réduites : rien ne bouge tout seul', (tester) async {
    final c = await open(tester, reduced: true, variant: 'colors');
    final (cell, _) = neighbor(c);
    await tester.tapAt(center(tester, cell));
    c.showHint();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.moves, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('lecteur d’écran : un nœud par tuile, qui la déplace', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final c = await open(tester);
    String label(int cell) =>
        '${c.tiles[cell] == 0 ? 'case vide' : 'tuile ${c.tiles[cell]}'}, '
        'ligne ${cell ~/ 3 + 1}, colonne ${cell % 3 + 1}';
    for (var i = 0; i < 9; i++) {
      expect(find.semantics.byLabel(label(i)), findsOne);
    }
    final blank = c.blank;
    final (cell, _) = neighbor(c);
    tester.semantics.performAction(
      find.semantics.byLabel(label(cell)),
      SemanticsAction.tap,
    );
    await tester.pumpAndSettle();
    expect(c.moves, 1);
    expect(c.blank, cell);
    expect(find.semantics.byLabel(label(blank)), findsOne);
    handle.dispose();
  });
}
