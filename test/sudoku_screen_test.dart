import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/storage/prefs_store.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_engine.dart';
import 'package:zen_puzzle_hub/features/sudoku/state/sudoku_controller.dart';
import 'package:zen_puzzle_hub/features/sudoku/ui/sudoku_board.dart';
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

  for (final variant in ['classic9', 'x9', 'knight9', 'jigsaw9']) {
    testWidgets('$variant : toutes les cases liées sont teintées', (
      tester,
    ) async {
      final c = SudokuController(
        SudokuEngine.generateWith(Prng(3), variant, Difficulty.easy),
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.square(
              dimension: 360,
              child: SudokuBoardView(controller: c),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      // Couleur du fond de chaque case, près de son bord.
      Future<List<int>> tints() async {
        final box = tester.renderObject<RenderRepaintBoundary>(
          find.descendant(
            of: find.byType(SudokuBoardView),
            matching: find.byType(RepaintBoundary),
          ),
        );
        final data = await tester.runAsync(() async {
          final image = await box.toImage();
          final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          image.dispose();
          return bytes!;
        });
        return [
          for (var i = 0; i < 81; i++)
            data!.getUint32(((i ~/ 9 * 40 + 20) * 360 + i % 9 * 40 + 4) * 4),
        ];
      }

      final before = await tints();
      const cell = 10;
      c
        ..select(cell)
        ..activeDigit = null;
      await tester.pump();
      final after = await tints();
      for (var i = 0; i < 81; i++) {
        expect(
          before[i] != after[i],
          i == cell || c.peers[cell].contains(i),
          reason: 'case $i',
        );
      }
    });
  }
}
