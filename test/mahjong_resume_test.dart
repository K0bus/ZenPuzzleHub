import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/mahjong/engine/mahjong_engine.dart';
import 'package:zen_puzzle_hub/features/mahjong/state/mahjong_controller.dart';

import 'harness/resume_harness.dart';

GameSession make(int seed, {String twist = 'none'}) => GameSession(
  kind: GameKind.mahjong,
  type: SessionType.free,
  difficulty: Difficulty.medium,
  seed: seed,
  variant: 'cross',
  twist: twist,
);

MahjongController open(int seed, {String twist = 'none'}) =>
    MahjongController(MahjongEngine.generate(make(seed, twist: twist)), seed);

/// Retire la paire proposée par l'indice.
void playPair(MahjongController c) {
  final pair = c.computeHint().cells;
  c.tap(pair[0]);
  c.tap(pair[1]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final twist in ['none', 'belts']) {
    test('reprise à l’identique, mélanges compris ($twist)', () {
      final c = open(5, twist: twist);
      playPair(c);
      c.shuffle();
      playPair(c);
      playPair(c);
      final saved = roundTrip(c);
      final r = open(5, twist: twist);
      expect(r.resume(saved), isTrue);
      expect(stateOf(r), stateOf(c));
      expect(r.lives, 2);
      expect(r.left, c.left);
      expect(r.shuffleSeq + r.removeSeq + r.beltMoves, 0);
      // Le prochain mélange tire les mêmes faces que sans interruption.
      c.shuffle();
      r.shuffle();
      expect(r.faces, c.faces);
      var guard = 0;
      while (!r.isOver && guard++ < 100) {
        playPair(r);
        playPair(c);
        expect(r.faces, c.faces);
      }
      expect(r.status, GameStatus.won);
    });
  }

  test('sauvegarde d’une autre grille ou abîmée : refusée', () {
    final c = open(5);
    playPair(c);
    final saved = roundTrip(c);
    expect(open(6).resume(saved), isFalse);
    final r = open(5);
    final before = stateOf(r);
    final state = saved['state'] as Map<String, dynamic>;
    final faces = state['faces'] as List;
    final present = state['present'] as List;
    for (final bad in <Map<String, dynamic>>[
      {...state, 'faces': faces.sublist(1)},
      {
        ...state,
        'faces': [99, ...faces.skip(1)],
      },
      {...state, 'present': List.filled(present.length, 0)},
      {
        ...state,
        // Une seule tuile de moins : une face reste sans jumelle.
        'present': List.filled(present.length, 1)..[0] = 0,
      },
      {...state, 'deals': 'x'},
      {},
    ]) {
      expect(r.resume({...saved, 'state': bad}), isFalse);
      expect(stateOf(r), before);
      expect(r.resumed, isFalse);
    }
  });

  testWidgets('l’écran rouvre une partie en cours', (tester) async {
    final c = open(5);
    playPair(c);
    await openSaved(tester, make(5), c);
    expect(find.text('${c.left ~/ 2} paires'), findsOneWidget);
  });

  testWidgets('une pile libérée se retire en deux appuis', (tester) async {
    // Il ne reste que deux tuiles posées exactement l'une sur l'autre.
    final c = open(5);
    final slots = c.slots;
    late int low, high;
    for (var a = 0; a < slots.length; a++) {
      for (var b = 0; b < slots.length; b++) {
        final s = slots[a], t = slots[b];
        if (s.x == t.x && s.y == t.y && t.z == s.z + 1) (low, high) = (a, b);
      }
    }
    final faces = List.of(c.faces);
    final twin = [
      for (var i = 0; i < faces.length; i++)
        if (i != high && faces[i] == faces[high]) i,
    ].first;
    final other = faces[low];
    faces[low] = faces[twin];
    faces[twin] = other;
    c.faces.setAll(0, faces);
    for (var i = 0; i < slots.length; i++) {
      c.present[i] = i == low || i == high;
    }
    final shown = await openSaved(tester, make(5), c) as MahjongController;
    expect(shown.released, isTrue);
    expect(find.textContaining('libérées'), findsOneWidget);
    for (var y = 200.0; y < 700 && shown.selected == null; y += 12) {
      for (var x = 20.0; x < 400 && shown.selected == null; x += 12) {
        await tester.tapAt(Offset(x, y));
        if (shown.selected != null) {
          expect(shown.selected, high);
          await tester.pump(const Duration(milliseconds: 100));
          // Un peu vers le bas à droite : les deux tuiles s'y superposent.
          await tester.tapAt(Offset(x + 12, y + 12));
          expect(shown.status, GameStatus.won);
          await tester.pump(const Duration(seconds: 3));
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
          return;
        }
      }
    }
    fail('pile introuvable');
  });
}
