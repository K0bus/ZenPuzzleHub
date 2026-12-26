import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/features/sudoku/tutorial/sudoku_tutorial.dart';

void main() {
  testWidgets('les démos du tutoriel Sudoku se dessinent à t=0, 0.5 et 1', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final tutorial = sudokuTutorial();
    expect(tutorial.steps.length, inInclusiveRange(4, 6));
    for (final step in tutorial.steps) {
      expect(step.demo, isNotNull);
      for (final t in [0.0, 0.5, 1.0, step.restAt]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(child: Builder(builder: (c) => step.demo!(c, t))),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
