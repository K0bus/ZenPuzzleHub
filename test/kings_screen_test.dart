import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/core/widgets/zen_ui.dart';
import 'package:zen_puzzle_hub/features/kings/state/kings_controller.dart';

import 'harness/open_resumed_game.dart';

void main() {
  testWidgets('un glisser sur le plateau s’annule en un appui', (tester) async {
    final c = await openResumedGame(
      tester,
      GameSession(
        kind: GameKind.kings,
        type: SessionType.free,
        difficulty: Difficulty.easy,
        seed: 7,
        variant: GameKind.kings.variants.first.id,
      ),
    ) as KingsController;
    final undo = find.byWidgetPredicate(
      (w) => w is ToolButton && w.label == 'Annuler',
    );
    expect(tester.widget<ToolButton>(undo).onTap, isNull);

    final board = tester.getRect(
      find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Board'),
    );
    final cell = board.width / c.size;
    await tester.dragFrom(
      board.topLeft + Offset(cell / 2, cell / 2),
      Offset(cell * (c.size - 1), 0),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(c.marks.take(c.size), everyElement(KingMark.dot));

    await tester.tap(undo);
    await tester.pump(const Duration(seconds: 1));
    expect(c.marks, everyElement(KingMark.none));
    expect(tester.widget<ToolButton>(undo).onTap, isNull);
  });
}
