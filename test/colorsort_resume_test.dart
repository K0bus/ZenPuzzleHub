import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/colorsort/engine/colorsort_engine.dart';
import 'package:zen_puzzle_hub/features/colorsort/state/colorsort_controller.dart';
import 'package:zen_puzzle_hub/features/colorsort/ui/colorsort_painter.dart';

import 'harness/resume_harness.dart';

GameSession make(int seed) => GameSession(
  kind: GameKind.colorSort,
  type: SessionType.free,
  difficulty: Difficulty.medium,
  seed: seed,
  variant: 'standard',
);

ColorSortController open(int seed) =>
    ColorSortController(ColorSortEngine.generate(make(seed)));

/// Joue le versement proposé par l'indice.
void playHint(ColorSortController c) {
  final h = c.computeHint().cells;
  c.tap(h[0]);
  c.tap(h[1]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reprise à l’identique, tube de renfort et historique compris', () {
    final c = open(4);
    playHint(c);
    playHint(c);
    c.addTube();
    // Un versement dans le tube de renfort.
    c.tap(c.tubes.indexWhere((t) => t.isNotEmpty));
    c.tap(c.tubes.length - 1);
    expect(c.moves, 3);
    c.tap(c.tubes.length - 1); // sélection en cours : jamais sauvée

    final r = open(4);
    expect(r.resume(roundTrip(c)), isTrue);
    expect(stateOf(r), stateOf(c));
    expect(r.tubes, c.tubes);
    expect(r.extraUsed, isTrue);
    expect(r.selected, isNull);
    expect(r.pourSerial, 0, reason: 'aucun versement à réanimer');

    for (var k = 0; k < 3; k++) {
      r.undo();
    }
    expect(r.tubes.take(r.puzzle.tubes.length), r.puzzle.tubes);
    expect(r.canUndo, isFalse);
    var guard = 0;
    while (!r.isOver && guard++ < 200) {
      playHint(r);
    }
    expect(r.status, GameStatus.won);
  });

  test('sauvegarde d’une autre grille ou abîmée : refusée', () {
    final c = open(4);
    playHint(c);
    final saved = roundTrip(c);
    expect(open(5).resume(saved), isFalse);
    final r = open(4);
    for (final bad in <Map<String, dynamic>>[
      {
        'extra': false,
        'pours': [0],
      },
      {
        'extra': false,
        'pours': [0, 99],
      },
      {
        'extra': false,
        'pours': [0, 0],
      },
      {'extra': 1, 'pours': <int>[]},
      {},
    ]) {
      expect(r.resume({...saved, 'state': bad}), isFalse);
      expect(r.tubes, r.puzzle.tubes);
      expect(r.extraUsed, isFalse);
      expect(r.canUndo, isFalse);
    }
  });

  testWidgets('l’écran rouvre une partie en cours', (tester) async {
    final c = open(4);
    playHint(c);
    c.addTube();
    await openSaved(tester, make(4), c);
    // Rien n'est animé à la réouverture.
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('chaque tube est un bouton pour le lecteur d’écran', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final c = open(4);
    playHint(c);
    final shown = await openSaved(tester, make(4), c) as ColorSortController;
    final i = shown.tubes.indexWhere((t) => t.isNotEmpty);
    final label = tubeLabel(shown.tubes[i], i, shown.capacity);
    final node = find.semantics.byLabel(label);
    expect(node, findsOne);
    tester.semantics.tap(node);
    await tester.pump();
    expect(shown.selected, i);
    expect(
      find.semantics.byLabel(label),
      isSemantics(label: label, isButton: true, isSelected: true),
    );
    semantics.dispose();
  });
}
