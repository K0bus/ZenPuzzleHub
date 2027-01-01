import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/parcels/engine/parcels_engine.dart';
import 'package:zen_puzzle_hub/features/parcels/state/parcels_controller.dart';

import 'harness/resume_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = freeSession(GameKind.parcels, Difficulty.medium, 21);
  final p = ParcelsEngine.generate(session);
  final n = p.size;

  void draw(ParcelsController c, Parcel q) => c
    ..dragStart(q.top * n + q.left)
    ..dragOver(q.bottom * n + q.right)
    ..dragEnd();

  /// Deux parcelles justes, une fausse par-dessus, une enlevée.
  ParcelsController played() {
    final c = ParcelsController(p);
    draw(c, p.solution[0]);
    draw(c, p.solution[1]);
    draw(c, p.solution.last);
    c.tap(p.solution.last.cells(n).first);
    draw(c, const Parcel(0, 0, 0, 1));
    return c;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }

  test('reprise, annulation puis victoire', () {
    final a = played();
    final b = ParcelsController(p);
    final untouched = stateOf(b);
    expect(b.resume(stored(a)), isTrue);
    expect(stateOf(b), stateOf(a));
    expect(b.fingerprint, a.fingerprint);
    while (b.canUndo) {
      b.undo();
    }
    expect(stateOf(b), untouched);
    final c = ParcelsController(p)..resume(stored(a));
    for (final q in p.solution) {
      draw(c, q);
    }
    expect(c.status, GameStatus.won);
  });

  test('un tracé en cours n’est pas gardé ; annuler l’abandonne', () {
    final a = ParcelsController(p);
    draw(a, p.solution[0]);
    final before = stateOf(a);
    a
      ..dragStart(0)
      ..dragOver(n * n - 1);
    expect(stateOf(a), before);
    a.undo();
    expect(a.draft, isNull);
    expect(a.placed, isEmpty);
    a
      ..dragOver(3)
      ..dragEnd();
    expect(a.placed, isEmpty);
  });

  test('sauvegarde étrangère ou abîmée refusée', () {
    final saved = stored(played());
    final other = ParcelsEngine.generate(
      freeSession(GameKind.parcels, Difficulty.medium, 22),
    );
    expect(ParcelsController(other).resume(saved), isFalse);
    final state = saved['state'] as Map<String, dynamic>;
    final placed = state['placed'] as List;
    expectRefused(ParcelsController(p), saved, [
      {},
      {...state, 'undo': <Object>[]},
      {...state, 'placed': <Object>[]},
      {
        ...state,
        'placed': [...placed, placed.first],
      },
      {
        ...state,
        'placed': [99999999],
      },
      {
        ...state,
        'placed': ['x'],
      },
      {
        ...state,
        'undo': [<Object>[]],
      },
      {
        'placed': <Object>[],
        'undo': [
          [0],
        ],
      },
    ]);
  });

  testWidgets('l’écran reprend la partie', (tester) async {
    await expectScreenResumes(tester, session, stored(played()));
  });

  testWidgets('glisser trace, toucher enlève, et l’on gagne', (tester) async {
    final c = await openGame(tester, session) as ParcelsController;
    final box = tester.getRect(find.byType(CustomPaint).last);
    final cs = box.width / n;
    Offset at(int r, int col) =>
        box.topLeft + Offset((col + 0.5) * cs, (r + 0.5) * cs);

    Future<void> drag(Offset from, Offset to) async {
      final g = await tester.startGesture(from);
      await g.moveTo(Offset.lerp(from, to, 0.6)!);
      await tester.pump(const Duration(milliseconds: 16));
      await g.moveTo(to);
      await tester.pump(const Duration(milliseconds: 16));
      await g.up();
      await tester.pump(const Duration(milliseconds: 16));
    }

    final first = p.solution.first;
    await drag(at(first.bottom, first.right), at(first.top, first.left));
    expect(c.placed, [first]);
    await tester.tapAt(at(first.top, first.left));
    await tester.pump();
    expect(c.placed, isEmpty);

    // Un doigt qui sort du plateau garde la case du bord ; un second doigt
    // posé pendant le tracé est ignoré.
    final g = await tester.startGesture(at(0, 0));
    await g.moveTo(at(0, 2));
    final second = await tester.startGesture(at(n - 1, n - 1), pointer: 77);
    await second.moveTo(at(n - 1, 0));
    await second.up();
    await g.moveTo(at(0, 0) - Offset(0, cs * 2) + Offset(cs, 0));
    await tester.pump();
    expect(c.draft, const Parcel(0, 0, 0, 1));
    await g.up();
    await tester.pump();
    expect(c.placed, [const Parcel(0, 0, 0, 1)]);

    for (final q in p.solution) {
      await drag(at(q.top, q.left), at(q.bottom, q.right));
    }
    expect(c.status, GameStatus.won);
    // La vague de victoire finie, plus rien ne tourne sur le plateau.
    await tester.pump(const Duration(milliseconds: 1050));
    await tester.pump(const Duration(milliseconds: 1050));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('un glissé interrompu par le système ne pose rien', (
    tester,
  ) async {
    final c = await openGame(tester, session) as ParcelsController;
    draw(c, p.solution.first);
    final before = stateOf(c);
    final box = tester.getRect(find.byType(CustomPaint).last);
    final cs = box.width / n;
    final g = await tester.startGesture(box.topLeft + Offset(cs / 2, cs / 2));
    await g.moveBy(Offset(cs, cs));
    await tester.pump();
    await g.moveBy(Offset(cs, cs));
    await tester.pump();
    expect(c.draft, isNotNull);
    await g.cancel();
    await tester.pump();
    expect(c.draft, isNull);
    expect(stateOf(c), before);
    await close(tester);
  });

  testWidgets('horloge éteinte au repos, allumée sous l’indice', (
    tester,
  ) async {
    final c = await openGame(tester, session) as ParcelsController;
    draw(c, p.solution.first);
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.hasRunningAnimations, isFalse);
    c.showHint();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.hasRunningAnimations, isTrue);
    c.clearHint();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.hasRunningAnimations, isFalse);
    await close(tester);
  });

  testWidgets('chaque case a un libellé à jour et une action', (tester) async {
    final semantics = tester.ensureSemantics();
    final c = await openGame(tester, session) as ParcelsController;
    final q = p.solution.first;
    String at(int r, int col) => 'ligne ${r + 1}, colonne ${col + 1}, ';
    for (final (r, col) in [(q.top, q.left), (q.bottom, q.right)]) {
      tester.semantics.performAction(
        find.semantics.byLabel(RegExp('^${at(r, col)}')),
        SemanticsAction.tap,
      );
      await tester.pump();
    }
    expect(c.placed, [q]);
    expect(
      find.semantics.byLabel(RegExp('parcelle de ${q.area} cases\$')),
      findsNWidgets(q.area),
    );
    semantics.dispose();
    await close(tester);
  });
}
