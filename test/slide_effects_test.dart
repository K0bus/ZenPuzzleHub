import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/widgets/effects_clock.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_engine.dart';
import 'package:zen_puzzle_hub/features/slide/state/slide_controller.dart';
import 'package:zen_puzzle_hub/features/slide/ui/slide_effects.dart';

void main() {
  late SlideController c;

  // 1 2 3 / 4 5 6 / _ 7 8
  setUp(() {
    c = SlideController(
      const SlidePuzzle(size: 3, tiles: [1, 2, 3, 4, 5, 6, 0, 7, 8]),
    );
  });
  tearDown(() => c.dispose());

  Offset at(SlideEffects fx, int tile) =>
      fx.positionOf(tile, c.tiles.indexOf(tile));

  testWidgets('coups enchaînés : la tuile repart d’où elle est affichée', (
    tester,
  ) async {
    final clock = EffectsClock(tester);
    final fx = SlideEffects(clock, c);
    expect(at(fx, 4), const Offset(0, 1));
    c.move(3); // le 4 descend
    expect(at(fx, 4), const Offset(0, 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final mid = at(fx, 4);
    expect(mid.dy, inExclusiveRange(1, 2));
    c.undo(); // demi-tour en plein vol
    expect(at(fx, 4), mid);
    await tester.pumpAndSettle();
    expect(at(fx, 4), const Offset(0, 1));
    expect(clock.isAnimating, isFalse);
    fx.dispose();
    clock.dispose();
  });

  testWidgets('glisser au doigt : lâcher ne fait pas sauter la tuile', (
    tester,
  ) async {
    final clock = EffectsClock(tester);
    final fx = SlideEffects(clock, c);
    fx.startDrag(8); // le 7 et le 8 vont vers la gauche
    fx.updateDrag(const Offset(0.3, 0)); // mauvais sens : rien
    expect(at(fx, 8), const Offset(2, 2));
    fx.updateDrag(const Offset(-0.25, 0.4));
    expect(at(fx, 7), const Offset(0.75, 2));
    expect(at(fx, 8), const Offset(1.75, 2));
    // Trop court et lent : retour depuis la position du doigt.
    expect(fx.endDrag(Offset.zero), isFalse);
    expect(at(fx, 8), const Offset(1.75, 2));
    await tester.pumpAndSettle();
    expect(at(fx, 8), const Offset(2, 2));

    // Assez loin, mais renvoyé d'un coup sec en arrière : refusé.
    fx.startDrag(8);
    fx.updateDrag(const Offset(-0.5, 0));
    expect(fx.endDrag(const Offset(8, 0)), isFalse);
    await tester.pumpAndSettle();

    // Court mais vif : validé, sans saut.
    fx.startDrag(8);
    fx.updateDrag(const Offset(-0.25, 0));
    expect(fx.endDrag(const Offset(-8, 0)), isTrue);
    c.move(8);
    expect(at(fx, 8), const Offset(1.75, 2));
    expect(fx.wonAt, isNotNull);
    await tester.pumpAndSettle();
    expect(at(fx, 8), const Offset(1, 2));
    expect(clock.isAnimating, isFalse);
    fx.dispose();
    clock.dispose();
  });

  testWidgets('le plateau change sous le doigt : les tuiles sont lâchées', (
    tester,
  ) async {
    final clock = EffectsClock(tester);
    final fx = SlideEffects(clock, c);
    c.move(3);
    await tester.pumpAndSettle();
    fx.startDrag(0);
    fx.updateDrag(const Offset(0, 0.5));
    c.undo();
    expect(fx.dragging, isFalse);
    expect(fx.endDrag(const Offset(0, 9)), isFalse);
    await tester.pumpAndSettle();
    for (var i = 0; i < 9; i++) {
      if (c.tiles[i] == 0) continue;
      expect(fx.positionOf(c.tiles[i], i), Offset(i % 3 + 0.0, i ~/ 3 + 0.0));
    }
    fx.dispose();
    clock.dispose();
  });

  testWidgets('l’indice respire, puis l’horloge s’arrête', (tester) async {
    final clock = EffectsClock(tester)..continuous = () => c.hint != null;
    final fx = SlideEffects(clock, c);
    c.showHint();
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(clock.isAnimating, isTrue);
    expect(fx.hinted, {c.hint!.cells.single});
    c.clearHint();
    await tester.pumpAndSettle();
    expect(clock.isAnimating, isFalse);
    fx.dispose();
    clock.dispose();
  });

  testWidgets('animations coupées : positions finales immédiates', (
    tester,
  ) async {
    final clock = EffectsClock(tester, enabled: false);
    final fx = SlideEffects(clock, c);
    fx.startDrag(8);
    fx.updateDrag(const Offset(-0.6, 0));
    expect(fx.endDrag(Offset.zero), isTrue);
    c.move(8);
    expect(at(fx, 8), const Offset(1, 2));
    fx.refuse(1);
    expect(fx.shake(1), 0);
    expect(clock.isAnimating, isFalse);
    fx.dispose();
    clock.dispose();
  });

  testWidgets('la célébration tient dans winDelay', (tester) async {
    expect(
      SlideEffects.waveDelay + SlideEffects.waveSeconds,
      lessThan(SlideEffects.winDelay.inMilliseconds / 1000),
    );
  });
}
