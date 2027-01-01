import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/widgets/game_scaffold.dart';
import 'package:zen_puzzle_hub/core/widgets/number_labels.dart';
import 'package:zen_puzzle_hub/features/binary/state/binary_controller.dart';
import 'package:zen_puzzle_hub/features/flood/state/flood_controller.dart';
import 'package:zen_puzzle_hub/features/flood/ui/flood_painter.dart';
import 'package:zen_puzzle_hub/features/hashi/state/hashi_controller.dart';
import 'package:zen_puzzle_hub/features/kings/state/kings_controller.dart';
import 'package:zen_puzzle_hub/features/mahjong/state/mahjong_controller.dart';
import 'package:zen_puzzle_hub/features/mahjong/ui/tile_face_painter.dart';
import 'package:zen_puzzle_hub/features/nonogram/state/nonogram_controller.dart';
import 'package:zen_puzzle_hub/features/numbersum/state/numbersum_controller.dart';
import 'package:zen_puzzle_hub/features/snap/state/snap_controller.dart';
import 'package:zen_puzzle_hub/features/sudoku/state/sudoku_controller.dart';

import 'harness/resume_harness.dart';

/// Ouvre une partie avec un lecteur d'écran, joue [body], puis ferme l'écran.
void testBoard<C extends GameController>(
  GameKind kind,
  Future<void> Function(WidgetTester tester, C c) body, {
  String title = 'se joue au lecteur d’écran',
}) => testWidgets('${kind.title} $title', (tester) async {
  final semantics = tester.ensureSemantics();
  final c = await openGame(tester, freeSession(kind, Difficulty.easy, 21)) as C;
  await body(tester, c);
  expect(tester.takeException(), isNull);
  semantics.dispose();
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
});

String at(int cell, int columns) =>
    'ligne ${cell ~/ columns + 1}, colonne ${cell % columns + 1}';

Future<void> act(
  WidgetTester tester,
  Pattern label, [
  SemanticsAction action = SemanticsAction.tap,
]) async {
  tester.semantics.performAction(find.semantics.byLabel(label), action);
  await tester.pump();
}

/// Le peintre du plateau : le seul à décrire ses cases.
CustomPainter boardPainter(WidgetTester tester) => tester
    .renderObjectList<RenderCustomPaint>(
      find.descendant(
        of: find.byType(GameScaffold),
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter?.semanticsBuilder != null,
        ),
      ),
    )
    .single
    .painter!;

/// Les libellés ne sont refaits que si l'état lu change, pas à chaque
/// notification.
Future<void> expectPrecise(
  WidgetTester tester,
  GameController c,
  VoidCallback move,
) async {
  final before = boardPainter(tester);
  // ignore: avoid_dynamic_calls
  (c as dynamic).notifyListeners();
  await tester.pump();
  final same = boardPainter(tester);
  expect(identical(same, before), isFalse, reason: 'peintre pas renouvelé');
  expect(same.shouldRebuildSemantics(before), isFalse);
  move();
  await tester.pump();
  expect(boardPainter(tester).shouldRebuildSemantics(same), isTrue);
}

void main() {
  testBoard<KingsController>(GameKind.kings, (tester, c) async {
    final n = c.size;
    final king = c.puzzle.solution[0];
    await act(tester, RegExp('^${at(king, n)}, [a-zê]+, vide\$'));
    expect(c.marks[king], KingMark.dot);
    await act(
      tester,
      RegExp('^${at(king, n)}, [a-zê]+, repère\$'),
      SemanticsAction.longPress,
    );
    expect(c.marks[king], KingMark.king);
    expect(
      find.semantics.byLabel(RegExp('^${at(king, n)}, [a-zê]+, roi\$')),
      findsOne,
    );
    expect(find.semantics.byLabel(RegExp('exclue')), findsAtLeast(2 * n - 2));
    final free = [
      for (var i = 0; i < n * n; i++)
        if (c.isOpen(i)) i,
    ].first;
    await expectPrecise(tester, c, () => c.tap(free));
  });

  testBoard<BinaryController>(GameKind.binary, (tester, c) async {
    final n = c.size;
    final free = c.cells.indexOf(0);
    final given = c.cells.indexWhere((v) => v != 0);
    expect(
      find.semantics.byLabel(RegExp('^${at(given, n)}, (soleil|lune), fixe')),
      findsOne,
    );
    await act(tester, RegExp('^${at(free, n)}, vide'));
    expect(c.cells[free], 1);
    expect(find.semantics.byLabel(RegExp('^${at(free, n)}, soleil')), findsOne);
    await expectPrecise(tester, c, () => c.tap(free));
  });

  testBoard<SudokuController>(GameKind.sudoku, (tester, c) async {
    final n = c.size;
    final free = c.values.indexOf(0);
    final given = c.values.indexWhere((v) => v != 0);
    expect(
      find.semantics.byLabel('${at(given, n)}, ${c.values[given]}, fixe'),
      findsOne,
    );
    await act(tester, '${at(free, n)}, vide');
    expect(c.selected, free);
    final digit = c.puzzle.solution[free];
    await act(tester, RegExp('^$digit, encore'));
    expect(c.values[free], digit);
    expect(find.semantics.byLabel('${at(free, n)}, $digit'), findsOne);
    await expectPrecise(tester, c, () => c.select(given));
  });

  testBoard<NumberSumController>(GameKind.numberSum, (tester, c) async {
    final n = c.size;
    final extra = c.puzzle.keep.indexOf(false);
    final kept = c.puzzle.keep.indexOf(true);
    await act(tester, '${at(extra, n)}, ${c.puzzle.values[extra]}, libre');
    expect(c.marks[extra], CellMark.removed);
    expect(
      find.semantics.byLabel(
        '${at(extra, n)}, ${c.puzzle.values[extra]}, retirée',
      ),
      findsOne,
    );
    await act(
      tester,
      '${at(kept, n)}, ${c.puzzle.values[kept]}, libre',
      SemanticsAction.longPress,
    );
    expect(c.marks[kept], CellMark.kept);
    for (final i in c.rowCells(0)) {
      if (!c.puzzle.keep[i] && c.marks[i] == CellMark.none) c.tap(i);
    }
    await tester.pump();
    final target = c.puzzle.rowTargets[0];
    final sum = 'ligne 1, somme à atteindre $target, somme actuelle $target';
    await act(tester, sum);
    expect(c.isLineLocked(0), isTrue);
    expect(find.semantics.byLabel('$sum, verrouillée'), findsOne);
  });

  testBoard<NonogramController>(GameKind.nonogram, (tester, c) async {
    final n = c.size;
    expect(
      find.semantics.byLabel(
        RegExp('^ligne 1 : ${c.targetClues(0).join(' ')}'),
      ),
      findsOne,
    );
    await act(tester, '${at(0, n)}, vide');
    expect(c.marks[0], NonoMark.filled);
    await act(tester, '${at(1, n)}, vide', SemanticsAction.longPress);
    expect(c.marks[1], NonoMark.crossed);
    expect(find.semantics.byLabel('${at(0, n)}, pleine'), findsOne);
    expect(find.semantics.byLabel('${at(1, n)}, croix'), findsOne);
    await expectPrecise(tester, c, () => c.tap(2));
  });

  testBoard<HashiController>(GameKind.hashi, (tester, c) async {
    final p = c.puzzle;
    final e = p.solution.indexWhere((v) => v > 0);
    final edge = p.edges[e];
    for (final i in [edge.a, edge.b]) {
      final isl = p.islands[i];
      await act(
        tester,
        RegExp('^${at(isl.y * p.width + isl.x, p.width)}, île de ${isl.n},'),
      );
    }
    expect(c.counts[e], 1);
    expect(
      find.semantics.byLabel(
        RegExp('${edge.horizontal ? 'à droite' : 'en bas'} 1 pont'),
      ),
      findsOne,
    );
    await expectPrecise(tester, c, () => c.cycle(e));
  });

  testBoard<FloodController>(GameKind.flood, (tester, c) async {
    final n = c.size;
    final first = c.currentColor;
    expect(
      find.semantics.byLabel('${at(0, n)}, ${floodNames[first]}, dans la zone'),
      findsOne,
    );
    expect(
      find.semantics.byLabel('${floodNames[first]}, couleur de la zone'),
      findsOne,
    );
    final next = c.puzzle.solution.first;
    await act(tester, floodNames[next]);
    expect(c.currentColor, next);
    expect(
      find.semantics.byLabel('${at(0, n)}, ${floodNames[next]}, dans la zone'),
      findsOne,
    );
    await expectPrecise(tester, c, c.undo);
  });

  testBoard<MahjongController>(GameKind.mahjong, (tester, c) async {
    final pair = c.computeHint().cells;
    String label(int i) {
      final s = c.slots[i];
      final x = c.slots.map((s) => s.x).reduce((a, b) => a < b ? a : b);
      final y = c.slots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
      String pos(int v) => '${v ~/ 2 + 1}${v.isOdd ? ',5' : ''}';
      return '^${tileFaceName(c.faces[i])}, libre, ligne ${pos(s.y - y)}, '
          'colonne ${pos(s.x - x)}(, étage ${s.z + 1})?\$';
    }

    final left = c.left;
    final labels = [for (final i in pair) RegExp(label(i))];
    await act(tester, labels[0]);
    expect(c.selected, pair[0]);
    await act(tester, labels[1]);
    expect(c.left, left - 2);
    expect(find.semantics.byLabel(labels[0]), findsNothing);
    final free = [
      for (var i = 0; i < c.present.length; i++)
        if (c.present[i] && c.isFree(i)) i,
    ].first;
    await expectPrecise(tester, c, () => c.tap(free));
  });

  testBoard<SnapController>(GameKind.snap, (tester, c) async {
    final n = c.size;
    final path = c.puzzle.path;
    Pattern cell(int i) => RegExp('^${at(i, n)}, ');
    await act(tester, RegExp('^${at(path[0], n)}, numéro 1, vide\$'));
    expect(c.trail, [path[0]]);
    // Une case éloignée n'a pas d'action.
    final far = find.semantics
        .byLabel(cell(path.last))
        .evaluate()
        .single
        .getSemanticsData();
    expect(far.hasAction(SemanticsAction.tap), isFalse);
    await act(tester, cell(path[1]));
    await act(tester, cell(path[2]));
    expect(c.trail, path.sublist(0, 3));
    // Toucher le trait le raccourcit.
    await act(tester, cell(path[1]));
    expect(c.trail, path.sublist(0, 2));
    await expectPrecise(tester, c, () => c.touch(path[2]));
    for (final i in path.skip(3)) {
      await act(tester, cell(i));
    }
    expect(c.status, GameStatus.won);
    expect(c.mistakes, 0);
  });

  testBoard<BinaryController>(GameKind.binary, (tester, c) async {
    // Les signes annoncés relient bien la case à la bonne voisine.
    final n = c.size, solution = c.puzzle.solution;
    final steps = {'en haut': -n, 'à droite': 1, 'en bas': n, 'à gauche': -1};
    var signs = 0;
    for (var i = 0; i < n * n; i++) {
      final label = find.semantics
          .byLabel(RegExp('^${at(i, n)}, '))
          .evaluate()
          .single
          .label;
      for (final MapEntry(key: where, value: step) in steps.entries) {
        final same = label.contains('pareil $where');
        if (!same && !label.contains('différent $where')) continue;
        signs++;
        expect(solution[i] == solution[i + step], same, reason: label);
      }
    }
    final printed = [
      ...c.puzzle.hSigns,
      ...c.puzzle.vSigns,
    ].where((s) => s != 0).length;
    expect(signs, 2 * printed);
  }, title: 'annonce ses signes');

  const kinds = [
    GameKind.kings,
    GameKind.binary,
    GameKind.sudoku,
    GameKind.numberSum,
    GameKind.nonogram,
    GameKind.hashi,
    GameKind.flood,
    GameKind.mahjong,
    GameKind.snap,
  ];
  for (final kind in kinds) {
    testWidgets('${kind.title} : toutes les variantes, avec indice', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      for (final v in kind.variants) {
        final c = await openGame(
          tester,
          GameSession(
            kind: kind,
            type: SessionType.free,
            difficulty: Difficulty.expert,
            seed: 5,
            variant: v.id,
          ),
        );
        c.showHint();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(
          find.semantics.byLabel(RegExp(r', indice$')),
          findsAtLeast(1),
          reason: v.id,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 5));
      }
      semantics.dispose();
    });
  }

  test('les nombres peints sont gardés, puis libérés', () {
    final labels = NumberLabels();
    final a = labels.get('3', 20, Colors.white);
    expect(labels.get('3', 20, Colors.white), same(a));
    expect(labels.get('3', 21, Colors.white), isNot(same(a)));
    labels.dispose();
    expect(a.debugDisposed, isTrue);
  });
}
