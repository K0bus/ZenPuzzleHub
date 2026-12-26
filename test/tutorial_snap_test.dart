import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zen_puzzle_hub/features/snap/tutorial/snap_tutorial.dart';

void main() {
  testWidgets('les démos Snap se dessinent sans erreur', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final step in snapTutorial().steps) {
      for (final t in [0.0, 0.5, 0.85, 1.0, step.restAt]) {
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
