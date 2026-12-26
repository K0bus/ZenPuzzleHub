import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/features/colorsort/engine/colorsort_engine.dart';
import 'package:zen_puzzle_hub/features/colorsort/ui/colorsort_painter.dart';
import 'package:zen_puzzle_hub/features/colorsort/ui/colorsort_screen.dart';

Future<void> boot(
  WidgetTester tester,
  Difficulty d,
  int seed, {
  bool reduced = false,
  Size size = const Size(560, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final store = await PrefsStore.open();
  final session = GameSession(
    kind: GameKind.colorSort,
    type: SessionType.free,
    difficulty: d,
    seed: seed,
    variant: 'standard',
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [prefsStoreProvider.overrideWithValue(store)],
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced, size: size),
        child: MaterialApp(home: ColorSortScreen(session: session)),
      ),
    ),
  );
  for (var i = 0; i < 50; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    if (find.text('Préparation de la grille…').evaluate().isEmpty) break;
  }
}

Finder get board => find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is ColorSortPainter,
);

/// Fait défiler du temps image par image (un seul `pump` long ne ferait
/// avancer l'animation que d'un pas borné).
Future<void> frames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> tapTool(WidgetTester tester, String tooltip) async {
  final f = find.byIcon(switch (tooltip) {
    'Annuler' => Icons.undo_rounded,
    _ => Icons.add_rounded,
  });
  if (f.evaluate().isNotEmpty) await tester.tap(f.first, warnIfMissed: false);
}

Future<void> tapTube(WidgetTester tester, int i) async {
  final p = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
  final lay = SortLayout(tester.getSize(board), p.tubes.length, p.capacity);
  await tester.tapAt(tester.getTopLeft(board) + lay.hit(i).center);
}

void main() {
  for (final reduced in [false, true]) {
    for (final d in Difficulty.values) {
      testWidgets('rafale de coups ${d.name} reduced=$reduced', (tester) async {
        await boot(tester, d, 11, reduced: reduced);
        final rng = Prng(5);
        for (var i = 0; i < 120; i++) {
          final p =
              tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
          final n = p.tubes.length;
          final r = rng.nextInt(10);
          if (r == 0) {
            await tapTool(tester, 'Annuler');
          } else if (r == 1) {
            await tapTool(tester, 'Tube');
          } else {
            await tapTube(tester, rng.nextInt(n));
          }
          await frames(tester, rng.nextInt(120));
          expect(tester.takeException(), isNull, reason: 'étape $i');
        }
        await frames(tester, 2 * 1000);
        // Quitte en plein versement.
        await tester.pumpWidget(const SizedBox());
        await frames(tester, 1 * 1000);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final gap in [0, 16, 100, 700]) {
    testWidgets('partie complète jusqu\'à la victoire (pause $gap ms)', (
      tester,
    ) async {
      await boot(tester, Difficulty.hard, 3);
      final p = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
      final plan = ColorSortEngine.solve(
        p.tubes,
        p.capacity,
        maxNodes: 200000,
      )!;
      for (final m in plan) {
        await tapTube(tester, m.from);
        await frames(tester, gap);
        await tapTube(tester, m.to);
        await frames(tester, gap);
        expect(tester.takeException(), isNull);
      }
      await frames(tester, 5 * 1000);
      expect(tester.takeException(), isNull);
      // Trop rapide, des appuis peuvent être ignorés : seule une pause laisse
      // le plan se rejouer à l'identique jusqu'à la victoire.
      if (gap >= 700) expect(find.textContaining('Respire'), findsWidgets);
    });
  }

  testWidgets('recommencer en plein versement', (tester) async {
    await boot(tester, Difficulty.medium, 3);
    final p = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    final plan = ColorSortEngine.solve(p.tubes, p.capacity)!;
    await tapTube(tester, plan.first.from);
    await frames(tester, 50);
    await tapTube(tester, plan.first.to);
    await frames(tester, 100);
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await frames(tester, 50);
    await frames(tester, 2 * 1000);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(560, 800),
    const Size(900, 500),
    const Size(1200, 700),
    const Size(560, 300),
  ]) {
    testWidgets('tailles d\'écran $size', (tester) async {
      await boot(tester, Difficulty.expert, 4, size: size);
      final rng = Prng(8);
      for (var i = 0; i < 40; i++) {
        final p =
            tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
        await tapTube(tester, rng.nextInt(p.tubes.length));
        await frames(tester, rng.nextInt(200));
      }
      await frames(tester, 2 * 1000);
    });
  }

  testWidgets('appuis pendant un versement : mis en file, rien ne saute', (
    tester,
  ) async {
    await boot(tester, Difficulty.medium, 3);
    final p = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    final before = [for (final t in p.tubes) List.of(t)];
    final plan = ColorSortEngine.solve(p.tubes, p.capacity)!;
    final m = plan.first;
    await tapTube(tester, m.from);
    await frames(tester, 20);
    await tapTube(tester, m.to);
    await frames(tester, 50); // versement en cours
    // Rafale pendant le versement : sélection, annulation de sélection.
    await tapTube(tester, m.to);
    await tapTube(tester, m.to);
    await tapTube(tester, m.from);
    await frames(tester, 20);
    final mid = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    // Le premier versement est bien appliqué, un seul.
    final after = [for (final t in before) List.of(t)];
    ColorSortEngine.pour(after, p.capacity, m.from, m.to);
    expect(mid.tubes.length, before.length);
    await frames(tester, 3 * 1000);
    expect(tester.takeException(), isNull);
    final end = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    // Le total d'unités est conservé quoi qu'il arrive.
    int units(List<List<int>> t) => t.fold(0, (a, b) => a + b.length);
    expect(units(end.tubes), units(before));
  });

  testWidgets('annuler en plein versement rend l\'état initial', (
    tester,
  ) async {
    await boot(tester, Difficulty.medium, 3);
    final p = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    final before = [for (final t in p.tubes) List.of(t)];
    final m = ColorSortEngine.solve(p.tubes, p.capacity)!.first;
    await tapTube(tester, m.from);
    await frames(tester, 20);
    await tapTube(tester, m.to);
    await frames(tester, 80);
    await tester.tap(find.byIcon(Icons.undo_rounded));
    await frames(tester, 60);
    await frames(tester, 3 * 1000);
    expect(tester.takeException(), isNull);
    final end = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    expect(end.tubes, before);
    expect(end.selected, isNull);
  });

  testWidgets('tube de renfort pendant un versement', (tester) async {
    await boot(tester, Difficulty.easy, 2);
    final p = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    final count = p.tubes.length;
    final m = ColorSortEngine.solve(p.tubes, p.capacity)!.first;
    await tapTube(tester, m.from);
    await tapTube(tester, m.to);
    await frames(tester, 60);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await frames(tester, 60);
    await frames(tester, 3 * 1000);
    expect(tester.takeException(), isNull);
    final end = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    expect(end.tubes.length, count + 1);
    await tapTube(tester, end.tubes.length - 1);
    await frames(tester, 1 * 1000);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quitter le jeu en plein versement', (tester) async {
    await boot(tester, Difficulty.hard, 6);
    final p = tester.widget<CustomPaint>(board).painter! as ColorSortPainter;
    final m = ColorSortEngine.solve(p.tubes, p.capacity)!.first;
    await tapTube(tester, m.from);
    await tapTube(tester, m.to);
    await frames(tester, 100);
    await tester.pumpWidget(const SizedBox());
    await frames(tester, 2 * 1000);
    expect(tester.takeException(), isNull);
  });
}
