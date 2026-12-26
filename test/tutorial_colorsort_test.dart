import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/features/colorsort/tutorial/colorsort_tutorial.dart';

void main() {
  testWidgets('les démos colorsort se dessinent sans erreur', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final step in colorSortTutorial().steps) {
      if (step.demo == null) continue;
      for (final t in [0.0, 0.5, 1.0, step.restAt]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: Builder(builder: (context) => step.demo!(context, t)),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
