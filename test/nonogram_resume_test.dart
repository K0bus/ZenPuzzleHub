import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/nonogram/engine/nonogram_engine.dart';
import 'package:zen_puzzle_hub/features/nonogram/state/nonogram_controller.dart';
import 'package:zen_puzzle_hub/features/nonogram/ui/nonogram_screen.dart';

import 'harness/resume_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = freeSession(GameKind.nonogram, Difficulty.medium, 21);
  final p = NonogramEngine.generate(session);
  final full = [
    for (var i = 0; i < p.solution.length; i++)
      if (p.solution[i]) i,
  ];
  final empty = [
    for (var i = 0; i < p.solution.length; i++)
      if (!p.solution[i]) i,
  ];

  NonogramController played() => NonogramController(p)
    ..tap(full[0])
    ..tap(empty[0], cross: true)
    ..beginStroke(NonoMark.filled, full[1])
    ..paint(full[2])
    ..paint(full[3])
    ..endStroke()
    ..toggleMode();

  test('une case touchée pendant un trait ne fait pas perdre le trait', () {
    final c = NonogramController(p)
      ..beginStroke(NonoMark.filled, full[0])
      ..tap(full[1])
      ..endStroke();
    // Une marque hors de l'historique ferait refuser la sauvegarde.
    expect(NonogramController(p).resume(stored(c)), isTrue);
    c
      ..undo()
      ..undo();
    expect(c.marks.every((m) => m == NonoMark.none), isTrue);
  });

  test('reprise, annulation puis victoire', () {
    final a = played();
    final b = NonogramController(p);
    final untouched = stateOf(b);
    expect(b.resume(stored(a)), isTrue);
    expect(stateOf(b), stateOf(a));
    expect(b.crossMode, isTrue);
    expect(b.fingerprint, a.fingerprint);
    while (b.canUndo) {
      b.undo();
    }
    expect(stateOf(b), untouched);
    b.resume(stored(a));
    b.undo();
    expect(b.marks[full[1]], NonoMark.none);
    b.toggleMode();
    for (final i in full.skip(1)) {
      b.tap(i);
    }
    expect(b.status, GameStatus.won);
  });

  test('le mode croix seul ne compte pas comme une partie entamée', () {
    final c = NonogramController(p);
    final untouched = stateOf(c);
    c.toggleMode();
    expect(stateOf(c), untouched);
  });

  test('un trait en cours n’est pas gardé ; annuler le termine', () {
    final c = NonogramController(p)..tap(full[0]);
    final before = stateOf(c);
    c
      ..beginStroke(NonoMark.filled, full[0])
      ..paint(full[1]);
    expect(c.marks[full[0]], NonoMark.none);
    expect(stateOf(c), before);
    c.undo();
    expect(stateOf(c), before);
    c.endStroke();
    expect(stateOf(c), before);
  });

  test('sauvegarde étrangère ou abîmée refusée', () {
    final saved = stored(played());
    final other = NonogramEngine.generate(
      freeSession(GameKind.nonogram, Difficulty.medium, 22),
    );
    expect(NonogramController(other).resume(saved), isFalse);
    final state = saved['state'] as Map<String, dynamic>;
    expectRefused(NonogramController(p), saved, [
      {},
      {...state, 'marks': '01'},
      {...state, 'marks': '9' * p.solution.length},
      {...state, 'undo': []},
      {...state, 'cross': 3},
      {
        ...state,
        'undo': [
          [9999, 0],
        ],
      },
    ]);
  });

  testWidgets('l’écran reprend la partie', (tester) async {
    await expectScreenResumes(tester, session, stored(played()));
  });

  testWidgets('l’indice se voit par-dessus une case remplie à tort', (
    tester,
  ) async {
    final c = await openGame(tester, session) as NonogramController;
    final ring = paints
      ..something(
        (method, args) =>
            method == #drawRRect &&
            (args[1] as Paint).style == PaintingStyle.stroke,
      );
    final board = find.descendant(
      of: find.byKey(const ValueKey('nonogram-board')),
      matching: find.byType(CustomPaint),
    );
    c.tap(c.puzzle.solution.indexOf(false));
    await tester.pump(const Duration(seconds: 1));
    expect(board.first, isNot(ring));
    c.showHint();
    await tester.pump(const Duration(seconds: 1));
    expect(c.hint!.cells, [c.puzzle.solution.indexOf(false)]);
    expect(board.first, ring);
  });

  testWidgets('un seul doigt trace ; un geste annulé ne marque rien', (
    tester,
  ) async {
    final c = await openGame(tester, session) as NonogramController;
    final box = tester.getRect(find.byKey(const ValueKey('nonogram-board')));
    final geo = NonogramGeo(c.puzzle);
    final cs = box.width / geo.units;
    Offset at(int r, int col) =>
        box.topLeft + Offset((geo.gw + col + .5) * cs, (geo.gh + r + .5) * cs);
    Set<int> filled() => {
      for (var i = 0; i < c.marks.length; i++)
        if (c.marks[i] == NonoMark.filled) i,
    };

    // Appui annulé avant d'avoir glissé : rien.
    final cancelled = await tester.startGesture(at(0, 0));
    await cancelled.cancel();
    await tester.pump(const Duration(milliseconds: 500));
    expect(c.canUndo, isFalse);
    expect(filled(), isEmpty);

    // Deuxième doigt pendant un trait : ignoré, jusqu'à son relâchement.
    final g = await tester.startGesture(at(1, 0), pointer: 20);
    await g.moveTo(at(1, 1));
    final second = await tester.startGesture(at(5, 5), pointer: 21);
    await second.moveTo(at(6, 6));
    await second.up();
    await g.moveTo(at(1, 2));
    // Un trait annulé garde ce qui est déjà tracé, en un seul coup.
    await g.cancel();
    await tester.pump(const Duration(milliseconds: 500));
    final n = c.size;
    expect(filled(), {n, n + 1, n + 2});
    c.undo();
    expect(filled(), isEmpty);
    expect(c.canUndo, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
