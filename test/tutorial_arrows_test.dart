import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/features/arrows/tutorial/arrows_tutorial.dart';

void main() {
  testWidgets('démos Flèches : rendu à t=0, 0.5 et 1 sans exception', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tutorial = arrowsTutorial();
    expect(tutorial.steps.length, inInclusiveRange(4, 6));
    for (final step in tutorial.steps) {
      final demo = step.demo;
      if (demo == null) continue;
      for (final t in [0.0, 0.25, 0.5, 0.75, 1.0, step.restAt]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(child: Builder(builder: (c) => demo(c, t))),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
