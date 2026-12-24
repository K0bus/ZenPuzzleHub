import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/hashi/engine/hashi_engine.dart';
import 'package:zen_puzzle_hub/features/hashi/state/hashi_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HashiPuzzle p;
  late HashiController c;
  setUp(() {
    p = HashiEngine.generateWith(Prng(5), Difficulty.easy);
    c = HashiController(p);
  });

  test('toucher cycle 0 → 1 → 2 → 0', () {
    final e = p.solution.indexWhere((n) => n > 0);
    c.cycle(e);
    expect(c.counts[e], 1);
    c.cycle(e);
    expect(c.counts[e], 2);
    c.cycle(e);
    expect(c.counts[e], 0);
  });

  test('un pont ne peut pas en croiser un autre', () {
    final big = HashiEngine.generateWith(Prng(11), Difficulty.hard);
    final cc = HashiController(big);
    final e = big.crossings.indexWhere((l) => l.isNotEmpty);
    final o = big.crossings[e].first;
    cc.cycle(e);
    cc.cycle(o);
    expect(cc.counts[o], 0);
    expect(cc.refusedEdge, o);
    expect(cc.message, isNotNull);
  });

  test('annuler remet le pont précédent', () {
    final e = p.solution.indexWhere((n) => n > 0);
    c.cycle(e);
    c.cycle(e);
    c.undo();
    expect(c.counts[e], 1);
    c.undo();
    expect(c.counts[e], 0);
    expect(c.canUndo, isFalse);
  });

  test('poser la solution gagne ; les îles comblées sont signalées', () {
    for (var e = 0; e < p.edges.length; e++) {
      for (var k = 0; k < p.solution[e]; k++) {
        c.cycle(e);
      }
    }
    expect(c.status, GameStatus.won);
    for (var i = 0; i < p.islands.length; i++) {
      expect(c.isSatisfied(i), isTrue);
    }
  });

  test('l’indice désigne un pont manquant ou en trop', () {
    final h = c.computeHint();
    expect(h.cells, hasLength(2));
    final e = p.solution.indexWhere((n) => n == 0);
    if (e >= 0) {
      c.cycle(e);
      expect(c.computeHint().message, contains('ne doivent pas'));
    }
  });
}
