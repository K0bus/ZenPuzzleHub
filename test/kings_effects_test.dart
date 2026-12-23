import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/seed/prng.dart';
import 'package:zen_puzzle_hub/features/kings/engine/kings_engine.dart';
import 'package:zen_puzzle_hub/features/kings/state/kings_controller.dart';
import 'package:zen_puzzle_hub/features/kings/ui/kings_effects.dart';

void main() {
  late KingsPuzzle p;
  late KingsController c;
  setUp(() {
    p = KingsEngine.generateWith(Prng(9), Difficulty.easy);
    c = KingsController(p);
  });
  tearDown(() => c.dispose());

  int wrongCell() {
    for (var col = 0; col < p.size; col++) {
      if (col != p.solution[0]) return col; // ligne 0, mauvaise colonne
    }
    throw StateError('grille trop petite');
  }

  testWidgets('un roi posé lance les effets puis le ticker s’arrête', (
    tester,
  ) async {
    final fx = KingsEffects(c, tester);
    final king = p.solution[0];
    c.longPress(king);
    expect(fx.kingAt.containsKey(king), isTrue);
    expect(fx.ripples, hasLength(1));
    expect(fx.isAnimating, isTrue);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(fx.isAnimating, isFalse);
    expect(fx.phase(fx.kingAt[king], KingsEffects.dropDuration), 1);
    // Le ticker doit être libéré avant la fin du test.
    fx.dispose();
  });

  testWidgets('les ronds déduits apparaissent en cascade depuis le roi', (
    tester,
  ) async {
    final fx = KingsEffects(c, tester);
    c.longPress(p.solution[0]);
    final starts = fx.dotAt.values.toList()..sort();
    expect(starts, isNotEmpty);
    expect(starts.first, greaterThanOrEqualTo(KingsEffects.landAfter * 0.6));
    expect(starts.last, greaterThan(starts.first));
    // Le ticker doit être libéré avant la fin du test.
    fx.dispose();
  });

  testWidgets('la ligne, la colonne et la couleur du roi sont complétées', (
    tester,
  ) async {
    final fx = KingsEffects(c, tester);
    final king = p.solution[0];
    c.longPress(king);
    final n = p.size;
    expect(fx.doneAt.keys.toSet(), {0, n + king, 2 * n + p.regions[king]});
    expect(fx.groupCells(0), [for (var k = 0; k < n; k++) k]);
    // Le ticker doit être libéré avant la fin du test.
    fx.dispose();
  });

  testWidgets('un roi refusé date l’erreur', (tester) async {
    final fx = KingsEffects(c, tester);
    c.longPress(wrongCell());
    expect(fx.errorAt, isNotNull);
    expect(fx.kingAt, isEmpty);
    // Le ticker doit être libéré avant la fin du test.
    fx.dispose();
  });

  testWidgets('sans animations, rien n’est daté et tout est final', (
    tester,
  ) async {
    final fx = KingsEffects(c, tester, enabled: false);
    c.longPress(p.solution[0]);
    expect(fx.kingAt, isEmpty);
    expect(fx.dotAt, isEmpty);
    expect(fx.isAnimating, isFalse);
    expect(fx.phase(123, 1), 1);
    // Le ticker doit être libéré avant la fin du test.
    fx.dispose();
  });

  testWidgets('la victoire lance une vague, un roi après l’autre', (
    tester,
  ) async {
    final fx = KingsEffects(c, tester);
    for (var r = 0; r < p.size; r++) {
      c.longPress(r * p.size + p.solution[r]);
    }
    expect(c.isOver, isTrue);
    expect(fx.wonAt, isNotNull);
    expect(
      fx.winStart(1) - fx.winStart(0),
      closeTo(KingsEffects.winStagger, 1e-9),
    );
    await tester.pump();
    await tester.pump(Duration(seconds: KingsEffects.winTotal(p.size).ceil()));
    expect(fx.isAnimating, isFalse);
    // Le ticker doit être libéré avant la fin du test.
    fx.dispose();
  });

  testWidgets('l’indice respire tant qu’il est affiché', (tester) async {
    final fx = KingsEffects(c, tester);
    c.showHint();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(fx.isAnimating, isTrue);
    expect(fx.hintPulse, inInclusiveRange(0, 1));
    c.clearHint();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fx.isAnimating, isFalse);
    // Le ticker doit être libéré avant la fin du test.
    fx.dispose();
  });
}
