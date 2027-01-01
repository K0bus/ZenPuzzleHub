import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/lights/engine/lights_engine.dart';
import 'package:zen_puzzle_hub/features/lights/state/lights_controller.dart';

import 'harness/resume_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = freeSession(GameKind.lights, Difficulty.medium, 21);
  final p = LightsEngine.generate(session);

  LightsController played() => LightsController(p)
    ..tap(0)
    ..tap(7)
    ..tap(12);

  void finish(LightsController c) {
    for (final cell in LightsEngine.solve(c.lit, c.size)!) {
      c.tap(cell);
    }
  }

  test('reprise, annulation puis victoire', () {
    final a = played();
    final b = LightsController(p);
    expect(b.resume(stored(a)), isTrue);
    expect(stateOf(b), stateOf(a));
    expect(b.lit, a.lit);
    expect(b.moves, 3);
    expect(b.fingerprint, LightsController(p).fingerprint);
    b.undo();
    expect(b.moves, 2);
    finish(b);
    expect(b.status, GameStatus.won);
  });

  test('sauvegarde étrangère ou abîmée refusée', () {
    final saved = stored(played());
    final other = LightsEngine.generate(
      freeSession(GameKind.lights, Difficulty.medium, 22),
    );
    expect(LightsController(other).resume(saved), isFalse);
    expectRefused(LightsController(p), saved, [
      {},
      {
        'moves': [0, 99],
      },
      {
        'moves': [-1],
      },
      {
        'moves': ['a'],
      },
    ]);
  });

  testWidgets('l’écran reprend la partie', (tester) async {
    await expectScreenResumes(tester, session, stored(played()));
  });

  testWidgets('une seule vibration de victoire', (tester) async {
    final calls = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final c = await openGame(tester, session) as LightsController;
    finish(c);
    await tester.pump();
    expect(c.status, GameStatus.won);
    expect(
      calls.where((a) => a == 'HapticFeedbackType.mediumImpact').length,
      1,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('chaque case a un libellé à jour et une action', (tester) async {
    final semantics = tester.ensureSemantics();
    final c = await openGame(tester, session) as LightsController;
    String label(int i) =>
        'ligne ${i ~/ c.size + 1}, colonne ${i % c.size + 1}, '
        '${c.lit[i] ? 'allumée' : 'éteinte'}';
    final before = label(7);
    tester.semantics.performAction(
      find.semantics.byLabel(before),
      SemanticsAction.tap,
    );
    await tester.pump();
    expect(c.history, [7]);
    expect(label(7), isNot(before));
    expect(find.semantics.byLabel(label(7)), findsOne);
    expect(find.semantics.byLabel(before), findsNothing);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
