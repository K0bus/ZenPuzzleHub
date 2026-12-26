import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/features/kings/tutorial/kings_tutorial.dart';

void main() {
  testWidgets('les démos Rois se rendent à t = 0, 0.5, 1', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tutorial = kingsTutorial();
    expect(tutorial.steps.length, inInclusiveRange(4, 6));
    for (final step in tutorial.steps) {
      for (final t in [0.0, 0.5, 1.0, step.restAt]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: Builder(builder: (c) => step.demo!(c, t))),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
